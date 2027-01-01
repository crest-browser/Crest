import SwiftUI

@MainActor
final class BrowserSettingsPageSession: BrowserPageSession {
    // MARK: - Variables

    private let browser: BrowserStore
    private let question: SettingsPageContent
    private let confirm: (SettingsConfirmedCommit) -> Void
    private let tab: BrowserSettingsTabState?
    private let select: ((SettingsDestination) -> Void)?
    private let present: ((SettingsSurface) -> Void)?
    private let openSpace: BrowserSettingsOpenSpaceAction?
    private let openWebsite: BrowserOpenWebsiteAction?
    private lazy var system = BrowserDefaultBrowserController()
    private let filters: BrowserAdBlockingPage?
    private let peek: (() -> Void)?

    var core: CrestCore { browser.core }
    var document: BrowserInternalPage.Document { .settings(question.destination) }

    // MARK: - Initializers

    init(
        browser: BrowserStore, destination: SettingsDestination, tab: BrowserSettingsTabState? = nil,
        select: ((SettingsDestination) -> Void)? = nil, present: ((SettingsSurface) -> Void)? = nil,
        openSpace: BrowserSettingsOpenSpaceAction? = nil, openWebsite: BrowserOpenWebsiteAction? = nil,
        updater: BrowserFilterListUpdater? = nil, peek: (() -> Void)? = nil,
        confirm: @escaping (SettingsConfirmedCommit) -> Void
    ) {
        self.browser = browser
        question = SettingsPageContent(
            destination: destination, workspaceID: browser.family.workspaceID,
            systemFeatures: BrowserPageTranslation.canTranslateAutomatically ? [.automaticTranslation] : [],
            windowID: browser.windowID)
        filters = destination == .adBlocking ? BrowserAdBlockingPage(core: browser.core, updater: updater) : nil
        self.tab = tab
        self.select = select
        self.present = present
        self.openSpace = openSpace
        self.openWebsite = openWebsite
        self.peek = peek
        self.confirm = confirm
    }

    // MARK: - Actions - Reading

    func follow(owner: AnyObject, refresh: @escaping @MainActor () -> Void) {
        if question.destination == .search, core.state.searchCatalog == nil { BrowserSearchCatalog.restore(into: core) }
        if question.destination == .general { system.refreshStatus() }
        if question.destination == .tabs || question.destination == .general { observeSystem(refresh) }
        filters?.refresh = refresh
        core.follow(question, owner: owner, refresh: refresh)
    }

    private func observeSystem(_ refresh: @escaping @MainActor () -> Void) {
        withObservationTracking {
            if question.destination == .general {
                _ = (system.reading, system.message, system.isWorking, tab?.consumedRouteRevision)
                _ = (previewSpace?.shown, BrowserDeviceAppearanceStore.shared.pictureInPictureAppearance)
            } else {
                _ = (TabTidying.shared.isOn, TabTidying.shared.settingsFootnote)
            }
        } onChange: { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                self.observeSystem(refresh)
                refresh()
            }
        }
    }

    private var previewSpace: SpaceModel? {
        if let source = tab?.pictureInPicturePreviewSpace,
            let space = browser.spaceModel(matching: source), !space.isLocked
        {
            return space
        }
        guard let space = browser.shownSpace, !space.isLocked else { return nil }
        return space
    }

    func snapshot() throws -> Data {
        var writer = WireWriter()
        question.destination.encode(into: &writer)
        try filters?.encode(into: &writer)
        switch question.destination {
        case .about:
            BrowserAboutBuildInformation.current.encode(into: &writer)
        case .general:
            system.encode(into: &writer)
            let frame = BrowserDeviceAppearanceStore.shared.pictureInPictureAppearance
            writer.writeDouble(frame.borderWidth)
            writer.writeDouble(frame.cornerRadius)
            let look = previewSpace?.shown
            writer.writePresence(look != nil)
            look?.encode(into: &writer)
            let revision = tab?.requestedSection == .pictureInPicture ? tab?.consumedRouteRevision ?? 0 : 0
            writer.writeInt(revision)
            if revision != 0 {
                Task { @MainActor [weak tab] in
                    if tab?.consumedRouteRevision == revision { tab?.requestedSection = nil }
                }
            }
        case .lookAndFeel:
            let appearance = BrowserDeviceAppearanceStore.shared
            let custom = appearance.tabs.color ?? appearance.address.color
            (browser.shownSpace?.identity.look.paint.primary ?? SpaceBranding.fallbackColor).encode(into: &writer)
            writer.writePresence(custom != nil)
            custom?.encode(into: &writer)
        case .tabs:
            let tidy = TabTidying.shared
            writer.writeBool(tidy.isOn)
            writer.writeBool(tidy.canToggle)
            writer.writeString(String(localized: tidy.settingsFootnote))
        case .search:
            guard let catalog = core.state.searchCatalog else { throw WireError.truncated }
            let preferences = BrowserAppPreferenceStore.shared
            writer.writeUUID(preferences.workspaceID ?? question.workspaceID)
            preferences.palette.encode(into: &writer)
            catalog.encode(into: &writer)
        default: break
        }
        var data = Data(writer.bytes)
        data.append(contentsOf: try core.encodedAnswer(question))
        return data
    }

    // MARK: - Actions - Editing

    func respond(to message: BrowserInternalPage.Message, data: Data) throws -> Data {
        switch message {
        case .preview where question.destination == .search:
            var reader = WireReader(Array(data))
            let preview = try SearchProviderPreview(from: &reader)
            try reader.finish()
            return Data(try core.encodedAnswer(preview))
        case .query, .preview:
            guard let filters else { throw WireError.malformed("Unavailable filter query") }
            return try message == .query ? filters.check(data) : filters.search(data)
        case .check, .request:
            guard question.destination == .general else {
                throw WireError.malformed("Unavailable default browser action")
            }
            try system.respond(to: message, data: data)
        case .open where question.destination == .privacy:
            let link = try core.query(question).spaceLink(in: data)
            openSpace?(link.spaceID, tab: link.tab)
        case .open:
            var reader = WireReader(Array(data))
            let destination = try SettingsDestination(from: &reader)
            try reader.finish()
            try require { control in
                if case .settingsDestinationControl(let row) = control { return row.destination == destination }
                return false
            }
            select?(destination)
        case .surface:
            var reader = WireReader(Array(data))
            let surface = try SettingsSurface(from: &reader)
            try reader.finish()
            try require { control in
                if case .settingsSurfaceControl(let row) = control { return row.surface == surface }
                return false
            }
            switch surface {
            case .tabTidying where TabTidying.shared.canToggle: TabTidying.shared.isOn.toggle()
            case .releaseNotes: openWebsite?.openReleaseNotes()
            case _ where surface.opensMacSheet: present?(surface)
            default: throw WireError.malformed("Unavailable settings surface")
            }
        case .edit:
            let edit = SettingsPageEdit(
                destination: question.destination, workspaceID: question.workspaceID,
                windowID: browser.windowID, edit: try decode(data), systemFeatures: question.systemFeatures)
            switch try core.query(edit).change {
            case .settingsImmediateCommit(let change):
                if let link = change.intent as? OpenSupportLink {
                    try link.open(using: openWebsite)
                } else if change.intent is ShowSamplePeek {
                    peek?()
                } else {
                    let preferences = BrowserAppPreferenceStore.shared
                    let spelling = preferences.checksSpelling
                    let result = send(change.intent)
                    if result.isEmpty, change.intent is RefreshFilterLists { filters?.update() }
                    if preferences.checksSpelling != spelling { preferences.recordWebKitSpellChecking() }
                    return result
                }
            case .settingsConfirmedCommit(let change): confirm(change)
            default: throw WireError.malformed("Unavailable settings edit")
            }
        default: throw WireError.malformed("Unavailable settings action")
        }
        return Data()
    }

    /// An older snapshot may still be visible when the engine or system stops offering a row.
    private func require(_ matches: (SettingsControl) -> Bool) throws {
        let answer = try core.query(question)
        guard answer.sections.contains(where: { $0.rows.contains { $0.isEnabled && matches($0.control) } })
        else { throw WireError.malformed("Unavailable settings row") }
    }
}
