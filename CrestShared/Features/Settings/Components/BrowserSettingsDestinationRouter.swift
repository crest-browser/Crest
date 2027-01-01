import SwiftUI

/// Routes core destinations into the Apple Settings presentation.
struct BrowserSettingsDestinationRouter: View {
    let destination: BrowserSettingsDestination
    let browser: BrowserStore
    let spaceAccess: BrowserSpaceAccessController
    let dataDeleter: any BrowserSpaceDataDeleting
    let cloudSync: BrowserCloudSyncController
    let permissionCenter: BrowserSitePermissionCenter
    let contentBlockingErrorDescription: String?
    /// How much of the passwords pane this shell puts on the page.
    let passwordLayout: BrowserPasswordSettingsLayout
    /// The Settings window's own search field, for a shell that has one.
    var passwordSearchText: Binding<String> = .constant("")
    /// What a shell that keeps the password manager elsewhere does when the pane
    /// is asked for it.
    var managePasswords: (() -> Void)? = nil
    /// Opens the import from another browser on this device, where the shell
    /// offers one.
    var importFromAnotherBrowser: (() -> Void)? = nil
    /// Absent where the shell has no rebindable command table.
    var shortcuts: BrowserShortcutStore? = nil
    var requestedSpaceID: UUID? = nil
    var requestRevision = 0
    /// The Space whose engine pages the feature flags pane shows, or nil
    /// while it is locked.
    var featureFlagsSpace: SpaceModel? = nil

    @ViewBuilder
    var body: some View {
        switch destination {
        #if os(iOS)
            case .adBlocking:
                BrowserAdBlockingSettingsPane(
                    browser: browser,
                    contentBlockingErrorDescription: contentBlockingErrorDescription)
            case .about:
                BrowserAboutSettingsPane(browser: browser)
            case .privacy:
                BrowserPrivacySettingsPane(
                    browser: browser, spaceAccess: spaceAccess, permissionCenter: permissionCenter)
            case .general, .tabs, .moreCustomization:
                BrowserSettingsCoreDestination(destination: destination, browser: browser)
            case .search:
                BrowserSearchSettingsPane(browser: browser)
            case .lookAndFeel:
                BrowserLookAndFeelSettingsPane(
                    browser: browser, space: browser.shownSpace.map(BrowserSpaceAppearance.init(space:)))
            case .links, .advanced:
                BrowserSettingsCoreDestination(
                    destination: destination, browser: browser,
                    surfaces: BrowserSettingsSurfaceViews(spaceAccess: spaceAccess)
                )
        #endif
        case .engines:
            #if os(macOS)
                BrowserEngineSettingsPane(core: browser.core)
            #endif
        case .shortcuts:
            #if os(macOS)
                shortcuts.map { shortcuts in
                    BrowserSettingsCoreDestination(
                        destination: .shortcuts, browser: browser,
                        surfaces: BrowserSettingsSurfaceViews(
                            shortcutsView: BrowserShortcutSettingsView(shortcuts: shortcuts)
                        ),
                        wrapsForm: false
                    )
                }
            #endif
        case .spaces:
            BrowserPlatformSpaceSettingsPane(
                browser: browser,
                spaceAccess: spaceAccess,
                dataDeleter: dataDeleter,
                requestedSpaceID: requestedSpaceID,
                requestRevision: requestRevision
            )
        case .sync:
            BrowserSyncSettingsView(browser: browser, cloudSync: cloudSync)
        case .extensions:
            BrowserEngineExtensionSettingsPane(browser: browser, spaceAccess: spaceAccess)
        case .passwords:
            BrowserAutofillSettingsPane(
                browser: browser,
                spaceAccess: spaceAccess,
                layout: passwordLayout,
                searchText: passwordSearchText,
                manage: managePasswords,
                requestedSpaceID: requestedSpaceID,
                requestRevision: requestRevision,
                importFromAnotherBrowser: importFromAnotherBrowser
            )
        case .featureFlags:
            BrowserEngineRegistration.featureFlagsPane(space: featureFlagsSpace, browser: browser)
        case .agents:
            #if os(macOS)
                BrowserAgentsSettingsPane(core: browser.core)
            #endif
        default:
            EmptyView()
        }
    }
}
