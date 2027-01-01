import SwiftUI

/// The native views drawn at Settings surface markers.
@MainActor
struct BrowserSettingsSurfaceViews {
    // MARK: - Variables

    var browser: BrowserStore?
    var space: SpaceModel?
    var dismissKeyboard: (@MainActor () -> Void)?
    var contentBlockingErrorDescription: String?
    var linkLabel: ((SettingsItem, String) -> BrowserAboutSettingsPane.SupportLinkRow?)?
    var appIdentityView: BrowserAboutSettingsPane.AppIdentity?
    var releaseNotesView: BrowserAboutSettingsPane.ReleaseNotes?
    var downloadSettings: BrowserSpaceDownloadSettings?
    var spaceLockView: BrowserSpaceAccessPolicySection?
    var savedSitePermissionsView: BrowserSavedSitePermissionSection?
    var websiteDataView: BrowserWebsiteDataSection?
    var clearBrowsingDataView: BrowserClearBrowsingDataSection?

    #if os(macOS)
        var shortcutsView: BrowserShortcutSettingsView?
    #else
        var searchProvidersView: BrowserSearchProvidersSettingsSection?
        var spaceAccess: BrowserSpaceAccessController?
        var appearanceAccentView: BrowserAppearanceAccentRow?
    #endif

    // MARK: - Actions - Surfaces

    @ViewBuilder fileprivate func filterEditor<Editor: View>(_ editor: (CrestCore) -> Editor) -> some View {
        if let core = browser?.core {
            editor(core).disabled(!core.state.filterLists.level.blocksContent)
        }
    }
}

extension SettingsPageSection {
    /// These native controls supply the section frame and any companion actions, including Reset All.
    var wholeSurface: SettingsSurface? {
        guard case .settingsSurfaceControl(let control) = rows.first?.control else { return nil }
        switch control.surface.member {
        case .defaultBrowser, .translationLanguages, .tabTidying, .searchProviders, .dataPortability,
            .chosenSpacePrivacy, .appIdentity, .shortcuts, .spaceLock, .savedSitePermissions, .websiteData,
            .clearBrowsingData, .adsAndTrackersFilterLists, .regionalFilterLists, .annoyancesFilterLists,
            .filterListUpdates, .customFilterLists, .customFilters, .blockingSites, .linkRoutes:
            return control.surface
        default: return nil
        }
    }
}

extension SettingsSurface {
    @MainActor @ViewBuilder func drawn(
        by drawer: BrowserSettingsSurfaceViews, routing: SettingsLinkRoutes? = nil
    ) -> some View {
        switch member {
        case .systemPermissions, .softwareUpdates, .pictureInPicturePreview, .engineFeatureFlags, .lookAndFeelPreview,
            .addressBarPlacement, .spaceIconDisplay, .appIcon, .windowLayout, .chosenSpacePrivacy, .spaceExtensions:
            EmptyView()
        case .translationLanguages: BrowserTranslationLanguagesSettingsSection()
        #if os(macOS)
            case .shortcuts: drawer.shortcutsView
            case .defaultBrowser, .dataPortability, .tabTidying, .linkRoutes, .paletteSections, .searchProviders,
                .appearanceAccent:
                EmptyView()
        #else
            case .shortcuts: EmptyView()
            case .defaultBrowser: BrowserDefaultBrowserSection()
            case .dataPortability:
                if let browser = drawer.browser, let spaceAccess = drawer.spaceAccess {
                    BrowserDataPortabilitySection(
                        browser: browser, spaceAccess: spaceAccess, showsMacOSImportRequirement: true)
                }
            case .tabTidying: BrowserTidySettingsSection()
            case .linkRoutes:
                if let browser = drawer.browser, let spaceAccess = drawer.spaceAccess {
                    BrowserLinkRoutingSettingsSection(browser: browser, spaceAccess: spaceAccess, routing: routing)
                }
            case .paletteSections: BrowserPaletteSectionsSettingsRows(preferences: .shared)
            case .searchProviders: drawer.searchProvidersView
            case .appearanceAccent: drawer.appearanceAccentView
        #endif
        case .appIdentity: drawer.appIdentityView
        case .releaseNotes: drawer.releaseNotesView
        case .adsAndTrackersFilterLists, .regionalFilterLists, .annoyancesFilterLists:
            if let core = drawer.browser?.core, let listGroup {
                BrowserFilterListGroupSettingsSection(core: core, group: listGroup)
            }
        case .filterListUpdates: drawer.filterEditor { BrowserFilterListUpdateSettingsSection(core: $0) }
        case .customFilterLists: drawer.filterEditor { BrowserCustomFilterListsSettingsSection(core: $0) }
        case .customFilters: drawer.filterEditor { BrowserCustomFiltersSettingsSection(core: $0) }
        case .blockingSites: drawer.filterEditor { BrowserBlockingSitesSettingsSection(core: $0) }
        case .downloadLocation:
            if let settings = drawer.downloadSettings {
                BrowserSpaceDownloadsSection(settings: settings).locationRows
            }
        case .spaceLock: drawer.spaceLockView
        case .savedSitePermissions: drawer.savedSitePermissionsView
        case .websiteData: drawer.websiteDataView
        case .clearBrowsingData: drawer.clearBrowsingDataView
        }
    }
}
