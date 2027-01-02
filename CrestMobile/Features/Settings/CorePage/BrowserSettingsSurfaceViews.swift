import SwiftUI

/// The native views drawn at Settings surface markers.
@MainActor
struct BrowserSettingsSurfaceViews {
    // MARK: - Variables

    var browser: BrowserStore?
    var space: SpaceModel?
    /// The colors Appearance's drawings lie on.
    var paint: SpacePaint?
    var dismissKeyboard: (@MainActor () -> Void)?
    var contentBlockingErrorDescription: String?
    var appIdentityView: BrowserAboutSettingsPane.AppIdentity?
    var releaseNotesView: BrowserAboutSettingsPane.ReleaseNotes?
    var spaceLockView: BrowserSpaceAccessPolicySection?
    var savedSitePermissionsView: BrowserSavedSitePermissionSection?
    var websiteDataView: BrowserWebsiteDataSection?
    var clearBrowsingDataView: BrowserClearBrowsingDataSection?

    var searchProvidersView: BrowserSearchProvidersSettingsSection?
    var spaceAccess: BrowserSpaceAccessController?
    var appearanceAccentView: BrowserAppearanceAccentRow?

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
            .appIdentity, .spaceLock, .savedSitePermissions, .websiteData,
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
            .addressBarPlacement, .appIcon, .windowLayout, .chosenSpacePrivacy, .spaceExtensions,
            .shortcuts, .downloadLocation, .touchLayout, .developmentSites:
            EmptyView()
        case .openTabsLook: BrowserPlatformOpenTabsDrawings(paint: drawer.paint)
        case .spaceIconDisplay: BrowserSpaceIconsAppearanceCards()
        case .translationLanguages: BrowserTranslationLanguagesSettingsSection()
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
        case .spaceLock: drawer.spaceLockView
        case .savedSitePermissions: drawer.savedSitePermissionsView
        case .websiteData: drawer.websiteDataView
        case .clearBrowsingData: drawer.clearBrowsingDataView
        }
    }
}
