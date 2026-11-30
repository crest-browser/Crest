import SwiftUI

/// The native views drawn at Settings surface markers.
@MainActor
struct BrowserSettingsSurfaceViews: SettingsSurfaceVisitor {
    // MARK: - Variables

    let previewSpace: SpaceModel?
    let widgetRuntime: BrowserSidebarWidgetRuntime?
    var searchProvidersView: (() -> AnyView)? = nil
    var searchProviderLabel: ((Int) -> AnyView?)? = nil
    var nativeSections: [SettingsSurface: () -> AnyView] = [:]
    var browser: BrowserStore?
    var space: SpaceModel?
    var dismissKeyboard: (@MainActor () -> Void)? = nil
    var contentBlockingErrorDescription: String? = nil
    var linkLabel: ((SettingsItem, String) -> AnyView?)? = nil
    var actionLabel: ((SettingsItem, String) -> AnyView?)? = nil

    // MARK: - Actions - Sections

    func wholeSection(_ section: SettingsSection) -> AnyView? {
        let surfaces: [SettingsSection: SettingsSurface] = [
            .defaultBrowser: .defaultBrowser,
            .translationLanguages: .translationLanguages,
            .tidy: .tabTidying,
            .sidebarWidgets: .sidebarWidgets,
            .searchProviders: .searchProviders,
            .systemPermissions: .systemPermissions,
            .importAndExport: .dataPortability,
            .chosenSpacePrivacy: .chosenSpacePrivacy,
            .appIdentity: .appIdentity,
            .softwareUpdates: .softwareUpdates,
            .releaseNotes: .releaseNotes,
            .shortcuts: .shortcuts,
            .spaceLock: .spaceLock,
            .sitePermissions: .savedSitePermissions,
            .websiteData: .websiteData,
            .clearBrowsingData: .clearBrowsingData,
            .adsAndTrackers: .adsAndTrackersFilterLists,
            .regionalFilterLists: .regionalFilterLists,
            .annoyancesFilterLists: .annoyancesFilterLists,
            .filterListUpdates: .filterListUpdates,
            .customFilterLists: .customFilterLists,
            .customFilters: .customFilters,
            .blockingSites: .blockingSites,
            .routing: .linkRoutes,
        ]
        return surfaces[section]?.visit(with: self)
    }

    // MARK: - Actions - Surfaces

    private func draw(_ surface: SettingsSurface) -> AnyView {
        nativeSections[surface]?() ?? AnyView(EmptyView())
    }

    func defaultBrowser() -> AnyView { AnyView(BrowserDefaultBrowserSection()) }

    func translationLanguages() -> AnyView { AnyView(BrowserTranslationLanguagesSettingsSection()) }

    func pictureInPicturePreview() -> AnyView {
        #if os(macOS)
            AnyView(BrowserPictureInPictureSettingsPreview(previewSpace: previewSpace))
        #else
            AnyView(EmptyView())
        #endif
    }

    func tabTidying() -> AnyView { AnyView(BrowserTidySettingsSection()) }

    func sidebarWidgets() -> AnyView {
        AnyView(widgetRuntime.map { BrowserSidebarWidgetSettingsSection(runtime: $0) })
    }

    func linkRoutes() -> AnyView { draw(.linkRoutes) }
    func appIdentity() -> AnyView { draw(.appIdentity) }
    func softwareUpdates() -> AnyView { draw(.softwareUpdates) }
    func releaseNotes() -> AnyView { draw(.releaseNotes) }
    func dataPortability() -> AnyView { draw(.dataPortability) }
    func paletteSections() -> AnyView {
        AnyView(BrowserPaletteSectionsSettingsRows(preferences: .shared))
    }
    func searchProviders() -> AnyView { searchProvidersView?() ?? AnyView(EmptyView()) }
    func adsAndTrackersFilterLists() -> AnyView { draw(.adsAndTrackersFilterLists) }
    func regionalFilterLists() -> AnyView { draw(.regionalFilterLists) }
    func annoyancesFilterLists() -> AnyView { draw(.annoyancesFilterLists) }
    func filterListUpdates() -> AnyView { draw(.filterListUpdates) }
    func customFilterLists() -> AnyView { draw(.customFilterLists) }
    func customFilters() -> AnyView { draw(.customFilters) }
    func blockingSites() -> AnyView { draw(.blockingSites) }
    func shortcuts() -> AnyView { draw(.shortcuts) }
    func engineFeatureFlags() -> AnyView { AnyView(EmptyView()) }
    func lookAndFeelPreview() -> AnyView { AnyView(EmptyView()) }
    func addressBarPlacement() -> AnyView { AnyView(EmptyView()) }
    func spaceIconDisplay() -> AnyView { AnyView(EmptyView()) }
    func appearanceAccent() -> AnyView { draw(.appearanceAccent) }
    func appIcon() -> AnyView { AnyView(EmptyView()) }
    func downloadLocation() -> AnyView { draw(.downloadLocation) }
    func spaceLock() -> AnyView { draw(.spaceLock) }
    func systemPermissions() -> AnyView { draw(.systemPermissions) }
    func chosenSpacePrivacy() -> AnyView { draw(.chosenSpacePrivacy) }
    func spaceExtensions() -> AnyView { AnyView(EmptyView()) }
    func savedSitePermissions() -> AnyView { draw(.savedSitePermissions) }
    func websiteData() -> AnyView { draw(.websiteData) }
    func clearBrowsingData() -> AnyView { draw(.clearBrowsingData) }
}
