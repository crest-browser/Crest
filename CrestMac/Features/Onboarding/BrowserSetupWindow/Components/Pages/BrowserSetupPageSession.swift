import SwiftUI

/// Only the visible step's presentation data leaves the Mac. Source URLs,
/// imported credentials, tabs and access prompts stay with the native flow.
@MainActor
final class BrowserSetupPageSession: BrowserPageSession {
    // MARK: - Static Variables

    /// Bring Tabs draws each browser's icon 32 points wide, on a Retina display.
    private static let iconSide = 64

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
    /// The icons already drawn, by app. Every change on the page sends its list again.
    private var icons: [URL: String] = [:]
    private lazy var system = BrowserDefaultBrowserController()
    private let menu = BrowserPageMenu()

    private var isCurrent: Bool {
        refresh != nil && flow.state?.place == place && !flow.holdsWalk
    }

    // MARK: - Initializers

    init(pages: BrowserSetupPages, document: BrowserInternalPage.Document, place: SetupPlace) {
        self.pages = pages
        self.document = document
        self.place = place
    }

    // MARK: - Actions - Reading

    func follow(owner: AnyObject, refresh: @escaping @MainActor () -> Void) {
        self.refresh = refresh
        if document == .home {
            if core.state.searchCatalog == nil { BrowserSearchCatalog.restore(into: core) }
            system.refreshStatus()
        }
        observe()
    }

    func retire() {
        refresh = nil
        menu.retire()
    }

    private func observe() {
        withObservationTracking {
            _ = flow.state
            switch document {
            case .home:
                _ = (core.state.searchCatalog, core.state.filterLists, system.reading, system.message, system.isWorking)
            case .bring: _ = (flow.offeredSources, flow.isImportSelectionLocked, flow.hasScanned)
            case .spaces, .space: _ = (setup.draft, setup.errorMessage)
            default: break
            }
        } onChange: { [weak self] in
            Task { @MainActor in
                guard let self, self.refresh != nil, self.flow.state?.place == self.place else { return }
                self.observe()
                self.refresh?()
            }
        }
    }

    func snapshot() throws -> Data {
        var writer = WireWriter()
        switch document {
        case .home:
            guard let catalog = core.state.searchCatalog else { throw WireError.truncated }
            let lists = core.state.filterLists
            HomePageSnapshot(
                status: system.pageStatus, default: catalog.default, defaultChoices: catalog.defaultChoices,
                level: lists.level, isCustomized: lists.isCustomized
            ).encode(into: &writer)
        case .bring: sources(into: &writer)
        case .review:
            guard let review = flow.review else { throw WireError.truncated }
            ImportPagePreview(
                title: review.title, shown: pages.shownSpaceID
            ).encode(into: &writer)
            let list = SetupImportList(workspaceID: flow.browser.family.workspaceID)
            return try writer.payload(appending: core.encodedAnswer(list))
        case .spaces:
            writer.writeString(setup.errorMessage ?? "")
            let list = SetupSpaceList(workspaceID: flow.browser.family.workspaceID)
            return try writer.payload(appending: core.encodedAnswer(list))
        case .space(let id, let first):
            guard let customization = setup.space(id)?.customization ?? flow.incoming(id)?.customization
            else { throw WireError.truncated }
            SpacePageDraft(
                spaceID: id, first: first, customization: customization, includesTiles: needsTiles
            ).encode(into: &writer)
            if needsTiles {
                needsTiles = false
                return try writer.payload(appending: core.encodedAnswer(LookTiles()))
            }
        default: throw WireError.truncated
        }
        return Data(writer.bytes)
    }

    private func sources(into writer: inout WireWriter) {
        let sources = flow.offeredSources
        offered = sources.map(\.id)
        ImportPageSnapshot(
            working: flow.isImportSelectionLocked, looked: flow.hasScanned, reading: flow.isReading,
            failure: flow.failure?.message, spaceCount: flow.review?.includedSpaceCount ?? 0,
            tabCount: flow.review?.includedTabCount ?? 0,
            sources: sources.map {
                ImportPageSource(
                    application: $0.application, title: $0.title, selected: flow.isSelected($0), icon: icon(of: $0))
            }
        ).encode(into: &writer)
    }

    private func icon(of source: BrowserInstalledImportSource) -> String? {
        if let drawn = icons[source.id] { return drawn }
        let drawn = source.iconPNG(side: Self.iconSide)?.base64EncodedString()
        icons[source.id] = drawn
        return drawn
    }

    // MARK: - Actions - Messages

    func respond(to message: BrowserInternalPage.Message, data: Data) throws -> Data {
        let unavailable = WireError.malformed("Unavailable setup action")
        guard isCurrent else { throw unavailable }
        switch (document, message) {
        case (.home, .edit):
            let intent = try WireReader.payload(data, CoreCodec.decodeIntent(from:))
            guard intent is ChooseDefaultSearch || intent is SetContentBlockingLevel else { throw unavailable }
            return send(intent)
        case (.home, .check), (.home, .request):
            try system.respond(to: message, data: data)
        case (.space(let id, _), .edit):
            guard let edit = try WireReader.payload(data, CoreCodec.decodeIntent(from:)) as? CustomizeSetupSpace,
                edit.spaceID == id
            else { throw unavailable }
            return send(edit)
        case (.space, .query):
            let query = try WireReader.payload(data, CoreCodec.decodeLookEditorQuery(from:))
            return Data(try core.encodedAnswer(query))
        case (.spaces, .add):
            let parent = data.isEmpty ? nil : try WireReader.payload(data) { try $0.readUUID() }
            if let parent {
                guard setup.space(parent)?.primaryID == nil, setup.space(parent) != nil else { throw unavailable }
                if let added = setup.addSubSpace(to: parent) { pages.openSpace(added) }
            } else if let added = setup.addSpace() {
                pages.openSpace(added)
            }
        case (.spaces, .open), (.spaces, .menu):
            let id = try WireReader.payload(data) { try $0.readUUID() }
            guard setup.space(id) != nil || flow.incoming(id) != nil else { throw unavailable }
            if message == .open {
                pages.openSpace(id)
            } else if let question = setup.menu(of: id) {
                let rows = try core.query(question).rows
                let selection = menu.choose(rows, at: NSEvent.mouseLocation)
                if let selection, isCurrent, setup.menu(of: id) == question, try core.query(question).rows == rows {
                    core.choose(selection)
                }
            }
        case (.bring, .scan) where data.isEmpty && !flow.hasScanned: flow.scanForMore()
        case (.bring, .retry) where data.isEmpty && flow.failure != nil && !flow.isImportSelectionLocked:
            guard let source = flow.chosenSource else { throw unavailable }
            flow.chooseSource(source)
        case (.bring, .choose), (.bring, .leave):
            let selection = try WireReader.payload(data, ImportPageSelection.init(from:))
            let index = selection.index
            let application = selection.application
            guard !flow.isImportSelectionLocked, offered.indices.contains(index),
                let source = flow.offeredSources.first(where: {
                    $0.id == offered[index] && $0.application == application
                })
            else { throw unavailable }
            if message == .leave {
                guard flow.isSelected(source) else { throw unavailable }
                flow.chooseSource(nil)
            } else if flow.isSelected(source), flow.hasIncomingSpaces {
                flow.show(.setupSourcePlace(SetupSourcePlace(source: application)))
            } else {
                flow.chooseSource(source)
            }
        case (.review, .open):
            let id = try WireReader.payload(data) { try $0.readUUID() }
            guard let item = flow.review?.spaces.first(where: { $0.included && $0.source.id == id }) else {
                throw unavailable
            }
            pages.shownSpaceID = item.destinationID ?? id
            refresh?()
        case (.review, .edit):
            let edit = try WireReader.payload(data, CoreCodec.decodeIntent(from:))
            guard edit is IncludeAllImportPasswords || edit is IncludeAllImportExtensions else { throw unavailable }
            return send(edit)
        default: throw unavailable
        }
        return Data()
    }
}
