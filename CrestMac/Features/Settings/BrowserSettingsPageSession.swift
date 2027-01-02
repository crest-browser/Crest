import SwiftUI

@MainActor
final class BrowserSettingsPageSession: BrowserPageSession {
    // MARK: - Variables

    private let browser: BrowserStore
    private let question: SettingsPageContent
    private var confirm: ((BrowserSettingsConfirmation) -> Void)?
    private let tab: BrowserSettingsTabState?
    private let select: ((SettingsDestination) -> Void)?
    private let present: ((SettingsSurface) -> Void)?
    private let openSpace: BrowserSettingsOpenSpaceAction?
    private let openWebsite: BrowserOpenWebsiteAction?
    private lazy var system = BrowserDefaultBrowserController()
    private let filters: BrowserAdBlockingPage?
    private let shortcuts: BrowserShortcutsPage?
    private let peek: (() -> Void)?

    var core: CrestCore { browser.core }
    var document: BrowserInternalPage.Document { .settings(question.destination) }

    // MARK: - Initializers

    init(
        browser: BrowserStore, destination: SettingsDestination, tab: BrowserSettingsTabState? = nil,
        select: ((SettingsDestination) -> Void)? = nil, present: ((SettingsSurface) -> Void)? = nil,
        openSpace: BrowserSettingsOpenSpaceAction? = nil, openWebsite: BrowserOpenWebsiteAction? = nil,
        updater: BrowserFilterListUpdater? = nil, peek: (() -> Void)? = nil,
        confirm: @escaping (BrowserSettingsConfirmation) -> Void
    ) {
        self.browser = browser
        question = SettingsPageContent(
            destination: destination, workspaceID: browser.family.workspaceID,
            systemFeatures: BrowserPageTranslation.canTranslateAutomatically ? [.automaticTranslation] : [],
            windowID: browser.windowID, coversWindow: false)
        filters = destination == .adBlocking ? BrowserAdBlockingPage(core: browser.core, updater: updater) : nil
        shortcuts = destination == .shortcuts ? BrowserShortcutsPage(core: browser.core, tab: tab) : nil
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
        observeReadings(refresh)
        filters?.refresh = refresh
        if let shortcuts { return shortcuts.follow(owner: owner, refresh: refresh) }
        core.follow(question, owner: owner, refresh: refresh)
    }

    /// Asks for the page again once anything its readings took changed.
    private func observeReadings(_ refresh: @escaping @MainActor () -> Void) {
        withObservationTracking {
            if let content = try? core.query(question) { _ = readings(for: content) }
        } onChange: { [weak self] in
            Task { @MainActor in
                guard let self, self.confirm != nil else { return }
                self.observeReadings(refresh)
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
        let answer = try core.encodedAnswer(question)
        let readings = readings(for: try WireReader.payload(Data(answer), SettingsPageContentAnswer.init(from:)))
        var writer = WireWriter()
        question.destination.encode(into: &writer)
        try filters?.encode(into: &writer)
        try shortcuts?.encode(into: &writer)
        SettingsPageReadings(readings: readings).encode(into: &writer)
        let revision = pictureRevision
        if revision != 0 {
            Task { @MainActor [weak tab] in
                if tab?.consumedRouteRevision == revision { tab?.requestedSection = nil }
            }
        }
        return writer.payload(appending: answer)
    }

    /// What this Mac reads for the rows `content` shows that the host draws,
    /// each thing once however many of the rows need it.
    private func readings(for content: SettingsPageContentAnswer) -> [SettingsReading] {
        var readings: [SettingsReading] = []
        for row in content.sections.flatMap(\.rows) {
            guard case .settingsSurfaceControl(let control) = row.control, let reading = reading(for: control.surface),
                !readings.contains(reading)
            else { continue }
            readings.append(reading)
        }
        return readings
    }

    /// What `surface` shows that only this Mac knows, or nil where the core's
    /// answer or the surface's own session holds it all.
    private func reading(for surface: SettingsSurface) -> SettingsReading? {
        switch surface.member {
        case .defaultBrowser:
            return .defaultBrowserSettingsReading(DefaultBrowserSettingsReading(status: system.pageStatus))
        case .pictureInPicturePreview:
            let frame = BrowserDeviceAppearanceStore.shared.pictureInPictureAppearance
            return .pictureInPictureSettingsReading(
                PictureInPictureSettingsReading(
                    border: frame.borderWidth, radius: frame.cornerRadius, space: previewSpace?.shown,
                    revision: pictureRevision))
        case .appIdentity, .releaseNotes:
            return .appIdentitySettingsReading(BrowserAboutBuildInformation.current.reading)
        case .appearanceAccent:
            let appearance = BrowserDeviceAppearanceStore.shared
            return .appearanceAccentSettingsReading(
                AppearanceAccentSettingsReading(
                    space: browser.shownSpace?.identity.look.paint.primary ?? SpaceBranding.fallbackColor,
                    custom: appearance.tabs.color ?? appearance.address.color))
        case .tabTidying:
            let tidy = TabTidying.shared
            return .tabTidyingSettingsReading(
                TabTidyingSettingsReading(
                    checked: tidy.isOn, enabled: tidy.canToggle, text: String(localized: tidy.settingsFootnote)))
        case .paletteSections, .searchProviders:
            guard let catalog = core.state.searchCatalog else { return nil }
            let preferences = BrowserAppPreferenceStore.shared
            return .searchSettingsReading(
                SearchSettingsReading(
                    workspaceID: preferences.workspaceID ?? question.workspaceID, palette: preferences.palette,
                    catalog: catalog))
        case .translationLanguages, .linkRoutes, .softwareUpdates, .dataPortability, .adsAndTrackersFilterLists,
            .regionalFilterLists, .annoyancesFilterLists, .filterListUpdates, .customFilterLists, .customFilters,
            .blockingSites, .shortcuts, .engineFeatureFlags, .lookAndFeelPreview, .addressBarPlacement,
            .spaceIconDisplay, .appIcon, .downloadLocation, .spaceLock, .systemPermissions, .chosenSpacePrivacy,
            .spaceExtensions, .savedSitePermissions, .websiteData, .clearBrowsingData, .windowLayout, .touchLayout,
            .openTabsLook, .developmentSites:
            return nil
        }
    }

    /// The link that asked for the picture-in-picture preview, or 0 for none.
    private var pictureRevision: Int {
        tab?.requestedSection == .pictureInPicture ? tab?.consumedRouteRevision ?? 0 : 0
    }

    // MARK: - Actions - Editing

    func retire() {
        confirm = nil
        shortcuts?.retire()
    }

    func respond(
        to message: BrowserInternalPage.Message, data: Data, in view: NSView,
        reply: @escaping @MainActor (Data) -> Void
    ) throws {
        if let shortcuts, message == .menu || message == .record || message == .nextKey {
            try shortcuts.respond(to: message, data: data, in: view, reply: reply)
        } else {
            reply(try respond(to: message, data: data))
        }
    }

    func respond(to message: BrowserInternalPage.Message, data: Data) throws -> Data {
        switch message {
        case .preview where question.destination == .search:
            let preview = try WireReader.payload(data, SearchProviderPreview.init(from:))
            return Data(try core.encodedAnswer(preview))
        case .query where shortcuts != nil, .choose:
            guard let shortcuts else { throw WireError.malformed("Unavailable shortcuts") }
            return try message == .query ? shortcuts.query(data) : shortcuts.choose(data)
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
            let destination = try core.query(question).destination(in: data)
            select?(destination)
        case .surface:
            let surface = try core.query(question).surface(in: data)
            switch surface {
            case .tabTidying where TabTidying.shared.canToggle: TabTidying.shared.isOn.toggle()
            case .releaseNotes: openWebsite?.openReleaseNotes()
            case _ where surface.opensMacSheet: present?(surface)
            default: throw WireError.malformed("Unavailable settings surface")
            }
        case .edit:
            let edit = SettingsPageEdit(
                destination: question.destination, workspaceID: question.workspaceID,
                windowID: browser.windowID, edit: try WireReader.payload(data, CoreCodec.decodeIntent(from:)),
                systemFeatures: question.systemFeatures)
            guard let confirm else { throw WireError.malformed("Inactive settings page") }
            return try resolve(edit, confirm: confirm) { try $0.apply($1) }
        default: throw WireError.malformed("Unavailable settings action")
        }
        return Data()
    }

    private func apply(_ intent: any Intent) throws -> Data {
        guard confirm != nil, browser.family.workspaceID == question.workspaceID else {
            throw WireError.malformed("Inactive settings page")
        }
        if let link = intent as? OpenSupportLink {
            try link.open(using: openWebsite)
            return Data()
        }
        if intent is ShowSamplePeek {
            peek?()
            return Data()
        }
        let result = send(intent)
        guard result.isEmpty else { return result }
        if intent is RefreshFilterLists { filters?.update() }
        if intent is ResetDeviceAppearance {
            BrowserMacDockTile.shared.resetIcon()
            BrowserMacDockTile.shared.keep(.system)
        }
        return result
    }
}
