import SwiftUI

struct MobileBrowserRootView: View {
    private let dataDeleter: any BrowserSpaceDataDeleting
    private let transientBrowsing: BrowserTransientBrowsingCoordinator
    private let suspendsCompactPagePresentation: Bool
    /// Whether the browser holds back its launch, opening nothing, as it does
    /// while it comes up behind a first launch's setup.
    private let holdsStartup: Bool
    /// Whether the page the browser opens on rises over setup as setup hands
    /// over to it.
    private let presentsPageOverSetup: Bool
    private let togglePrivateBrowsing: () -> Void
    private let closePrivateBrowsing: () -> Void

    @State private var model: MobileBrowserRootModel
    /// A settings link the window was asked to open, which the browser opens
    /// in Settings and then clears.
    @Binding private var settingsLink: SettingsLink?
    /// Whether this window opens the settings links the core asks to show,
    /// so it registers for them once however often it appears.
    @State private var followsSettingsLinks = false
    @Environment(\.scenePhase) private var scenePhase

    init(
        browser: BrowserStore,
        pages: MobileBrowserPageStore,
        dataDeleter: any BrowserSpaceDataDeleting,
        navigation: MobileBrowserNavigationState,
        transientBrowsing: BrowserTransientBrowsingCoordinator,
        spaceAccess: BrowserSpaceAccessController = BrowserSpaceAccessController(),
        windowState: BrowserWindowStateStore? = nil,
        suspendsCompactPagePresentation: Bool = false,
        holdsStartup: Bool = false,
        presentsPageOverSetup: Bool = false,
        startupBehavior: StartupBehavior = .showStartPage,
        settingsLink: Binding<SettingsLink?> = .constant(nil),
        togglePrivateBrowsing: @escaping () -> Void,
        closePrivateBrowsing: @escaping () -> Void
    ) {
        self.dataDeleter = dataDeleter
        _settingsLink = settingsLink
        self.transientBrowsing = transientBrowsing
        self.suspendsCompactPagePresentation = suspendsCompactPagePresentation
        self.holdsStartup = holdsStartup
        self.presentsPageOverSetup = presentsPageOverSetup
        self.togglePrivateBrowsing = togglePrivateBrowsing
        self.closePrivateBrowsing = closePrivateBrowsing
        let fallbackWidth =
            windowState?.sidebarWidth.map { CGFloat($0) }
            ?? BrowserSidebarWidthPreference.value(
                forKey: MobileBrowserRootPreferences.adaptiveSidebarWidthKey,
                default: MobileBrowserRootLayout.defaultRegularSidebarWidth
            )
        _model = State(
            initialValue: MobileBrowserRootModel(
                browser: browser,
                pages: pages,
                navigation: navigation,
                spaceAccess: spaceAccess,
                windowState: windowState,
                startupBehavior: startupBehavior,
                persistedSidebarWidth:
                    windowState?.sidebarWidth.map { CGFloat($0) }
                    ?? fallbackWidth
            )
        )
    }

    var body: some View {
        MobileBrowserRootContent(
            model: model,
            dataDeleter: dataDeleter,
            transientBrowsing: transientBrowsing,
            suspendsCompactPagePresentation: suspendsCompactPagePresentation,
            holdsStartup: holdsStartup,
            presentsPageOverSetup: presentsPageOverSetup,
            togglePrivateBrowsing: togglePrivateBrowsing,
            closePrivateBrowsing: closePrivateBrowsing
        )
        // The side toolbar sits over the Space's atmosphere, so its glass
        // follows the Space's tone as the sidebar's controls do.
        .modifier(MobileBrowserSideToolbarHost(browser: model.browser))
        .environment(model.sidebarInteraction)
        .environment(\.browserNativeTabs, model.pages.nativeTabs)
        .environment(\.browserTabPictures, model.pages.tabPictures)
        .environment(
            \.browserSettingsTabContent,
            BrowserSettingsTabContent { runtime in
                MobileBrowserSettingsView(
                    browser: model.browser, pages: model.pages, spaceAccess: model.spaceAccess,
                    dataDeleter: dataDeleter,
                    state: runtime.model(MobileBrowserSettingsState.self, make: MobileBrowserSettingsState.init),
                    isInTab: true,
                    liveSpaceSelection: BrowserSettingsLiveSpaceSelection { id in
                        model.settings.selectLiveSpace(id, matching: runtime.assignment)
                    })
            }
        )
        .environment(
            \.browserNativeTabActions,
            BrowserNativeTabActions(
                browser: model.browser, spaceAccess: model.spaceAccess,
                didOpenURL: { model.pages.select() })
        )
        .onChange(of: scenePhase, initial: true) { _, phase in model.sceneDidChange(to: phase) }
        .onChange(of: settingsLink, initial: true) { _, link in
            guard let link else { return }
            model.settings.open(link)
            settingsLink = nil
        }
        .onAppear(perform: followSettingsLinks)
    }

    /// Opens each settings link the core asks to show, such as one typed in
    /// the address field, when it names this window, or names none and this
    /// window's scene was the last one active, for as long as the window's
    /// model lives.
    private func followSettingsLinks() {
        guard !followsSettingsLinks else { return }
        followsSettingsLinks = true
        PlatformActionRequested.followSettingsLinks(model) { [weak model] link, windowID in
            guard let model else { return }
            if let windowID {
                if let ownID = model.windowState?.id, windowID != ownID { return }
            } else if MobileBrowserRootModel.lastActive !== model {
                return
            }
            model.settings.open(link)
        }
    }
}

#Preview(
    "Mobile Browser - Compact",
    traits: .fixedLayout(width: 393, height: 852)
) {
    let fixture = MobileBrowserPreviewFixture()
    MobileBrowserRootView(
        browser: fixture.browser,
        pages: fixture.pages,
        dataDeleter: fixture.pages,
        navigation: MobileBrowserNavigationState(),
        transientBrowsing: BrowserTransientBrowsingCoordinator(),
        spaceAccess: fixture.spaceAccess,
        windowState: fixture.windowState,
        togglePrivateBrowsing: {},
        closePrivateBrowsing: {}
    )
}

#Preview(
    "Mobile Browser - Expanded",
    traits: .fixedLayout(width: 1_024, height: 768)
) {
    let fixture = MobileBrowserPreviewFixture()
    MobileBrowserRootView(
        browser: fixture.browser,
        pages: fixture.pages,
        dataDeleter: fixture.pages,
        navigation: MobileBrowserNavigationState(),
        transientBrowsing: BrowserTransientBrowsingCoordinator(),
        spaceAccess: fixture.spaceAccess,
        windowState: fixture.windowState,
        togglePrivateBrowsing: {},
        closePrivateBrowsing: {}
    )
}
