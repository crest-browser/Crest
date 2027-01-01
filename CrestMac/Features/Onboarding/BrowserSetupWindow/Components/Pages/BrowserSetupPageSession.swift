import SwiftUI

/// Only the visible step's presentation data leaves the Mac. Source URLs,
/// imported credentials, tabs and access prompts stay with the native flow.
@MainActor
final class BrowserSetupPageSession: BrowserPageSession {
    // MARK: - Variables

    let document: BrowserInternalPage.Document
    private let place: SetupPlace
    private let pages: BrowserSetupPages
    private var flow: BrowserOnboardingFlow { pages.flow }
    private var setup: BrowserManualSetupModel { flow.manualSetup }
    var core: CrestCore { setup.core }
    private var needsTiles = true
    private var refresh: (() -> Void)?
    private var offered: [URL] = []

    // MARK: - Initializers

    init(pages: BrowserSetupPages, document: BrowserInternalPage.Document, place: SetupPlace) {
        self.pages = pages
        self.document = document
        self.place = place
    }

    // MARK: - Actions - Reading

    func follow(owner: AnyObject, refresh: @escaping @MainActor () -> Void) {
        self.refresh = refresh
        observe()
    }

    private func observe() {
        withObservationTracking {
            _ = flow.state
            switch document {
            case .bring: _ = (flow.offeredSources, flow.isImportSelectionLocked, flow.hasScanned)
            case .spaces, .space: _ = (setup.draft, setup.errorMessage)
            default: break
            }
        } onChange: { [weak self] in
            Task { @MainActor in
                guard let self, self.flow.state?.place == self.place else { return }
                self.observe()
                self.refresh?()
            }
        }
    }

    func snapshot() throws -> Data {
        var writer = WireWriter()
        switch document {
        case .bring: sources(into: &writer)
        case .review:
            guard let review = flow.review else { throw WireError.truncated }
            writer.writeString(flow.chosenSource?.title ?? review.title)
            writer.writePresence(pages.shownSpaceID != nil)
            if let id = pages.shownSpaceID { writer.writeUUID(id) }
            let list = SetupImportList(workspaceID: flow.browser.family.workspaceID)
            return Data(writer.bytes + (try core.encodedAnswer(list)))
        case .spaces:
            writer.writeString(setup.errorMessage ?? "")
            let list = SetupSpaceList(workspaceID: flow.browser.family.workspaceID)
            return Data(writer.bytes + (try core.encodedAnswer(list)))
        case .space(let id, let first):
            guard let customization = setup.space(id)?.customization ?? flow.incoming(id)?.customization
            else { throw WireError.truncated }
            writer.writeUUID(id)
            writer.writeBool(first)
            customization.encode(into: &writer)
            writer.writePresence(needsTiles)
            if needsTiles {
                needsTiles = false
                return Data(writer.bytes + (try core.encodedAnswer(LookTiles())))
            }
        default: throw WireError.truncated
        }
        return Data(writer.bytes)
    }

    private func sources(into writer: inout WireWriter) {
        writer.writeBool(flow.isImportSelectionLocked)
        writer.writeBool(flow.hasScanned)
        writer.writeBool(flow.isReading)
        switch flow.failure?.message {
        case .verbatim(let text): writer.writeString(text)
        case .localized(let text): writer.writeString(String(localized: text))
        case nil: writer.writeString("")
        }
        writer.writeBool(flow.failure != nil && flow.chosenSource != nil)
        let sources = flow.offeredSources
        offered = sources.map(\.id)
        writer.writeCount(sources.count)
        for source in sources {
            let chosen = flow.isSelected(source)
            source.application.encode(into: &writer)
            writer.writeString(source.title)
            writer.writeBool(chosen)
            if chosen, let review = flow.review, review.hasIncludedSpaces {
                writer.writeString(
                    String(
                        localized:
                            "^[\(review.spaces.filter(\.included).count) Space](inflect: true) · ^[\(review.includedTabCount) tab](inflect: true)"
                    ))
            } else {
                writer.writeString("")
            }
        }
    }

    // MARK: - Actions - Messages

    func respond(to message: BrowserInternalPage.Message, data: Data) throws -> Data {
        let unavailable = WireError.malformed("Unavailable setup action")
        guard flow.state?.place == place, !flow.isCompletingSetup, !flow.isCommittingImport else { throw unavailable }
        var reader = WireReader(Array(data))
        switch (document, message) {
        case (.space(let id, _), .edit):
            guard let edit = try decode(data) as? CustomizeSetupSpace, edit.spaceID == id else { throw unavailable }
            return send(edit)
        case (.space, .query):
            let query = try CoreCodec.decodeQuery(from: &reader)
            try reader.finish()
            guard query is LookChoices || query is LookPaint || query is EditedLook || query is EditedFillDraft
            else { throw unavailable }
            return Data(try core.encodedAnswer(query))
        case (.spaces, .add):
            let parent = data.isEmpty ? nil : try reader.readUUID()
            try reader.finish()
            if let parent {
                guard setup.space(parent)?.primaryID == nil, setup.space(parent) != nil else { throw unavailable }
                if let added = setup.addSubSpace(to: parent) { pages.openSpace(added) }
            } else if let added = setup.addSpace() {
                pages.openSpace(added)
            }
        case (.spaces, .open), (.spaces, .menu):
            let id = try reader.readUUID()
            try reader.finish()
            guard setup.space(id) != nil || flow.incoming(id) != nil else { throw unavailable }
            if message == .open {
                pages.openSpace(id)
            } else if let menu = setup.menu(of: id) {
                CoreAppKitMenu(rows: try core.query(menu).rows) { [core] in core.choose($0) }
                    .make().popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
            }
        case (.bring, .scan) where data.isEmpty && !flow.hasScanned: flow.scanForMore()
        case (.bring, .retry) where data.isEmpty && flow.failure != nil && !flow.isImportSelectionLocked:
            flow.readChosenSourceAgain()
        case (.bring, .choose), (.bring, .leave):
            let index = try reader.readInt()
            let application = try ImportSource(from: &reader)
            try reader.finish()
            guard !flow.isImportSelectionLocked, offered.indices.contains(index),
                let source = flow.offeredSources.first(where: {
                    $0.id == offered[index] && $0.application == application
                })
            else { throw unavailable }
            if message == .leave {
                guard flow.isSelected(source) else { throw unavailable }
                flow.chooseSource(source)
            } else if flow.isSelected(source), flow.hasIncomingSpaces {
                flow.show(.setupSourcePlace(SetupSourcePlace(source: application)))
            } else {
                flow.chooseSource(source)
            }
        case (.review, .open):
            let id = try reader.readUUID()
            try reader.finish()
            guard let item = flow.review?.spaces.first(where: { $0.included && $0.source.id == id }) else {
                throw unavailable
            }
            pages.shownSpaceID = item.destinationID ?? id
            refresh?()
        case (.review, .edit):
            let edit = try decode(data)
            guard edit is IncludeAllImportPasswords || edit is IncludeAllImportExtensions else { throw unavailable }
            return send(edit)
        default: throw unavailable
        }
        return Data()
    }
}
