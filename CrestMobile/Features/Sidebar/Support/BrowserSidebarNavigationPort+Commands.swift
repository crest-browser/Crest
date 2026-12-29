import Foundation

extension BrowserSidebarNavigationPort {
    /// Binds the sidebar's navigation strip to the page a window's `commands`
    /// act on, so its buttons say what they would do: the Peek open over the
    /// shown tab, or else the tab's own page.
    ///
    /// The page is optional because the compact shell has none at all between
    /// tabs. Absent, every question answers the way an empty strip needs it to.
    init(commands: MobileCommandActions?, showHistory: @escaping () -> Void) {
        let page: () -> MobileBrowserPage? = { commands?.content?.commandPage }
        self.init(
            canGoBack: { page()?.live.canGoBack == true },
            canGoForward: { page()?.live.canGoForward == true },
            backHistory: { page()?.backHistory ?? [] },
            forwardHistory: { page()?.forwardHistory ?? [] },
            perform: { commands?.perform($0) },
            goBackToHistoryItem: { page()?.goToHistory($0) },
            goForwardToHistoryItem: { page()?.goToHistory($0) },
            showHistory: showHistory,
            isLoading: { page()?.live.isLoading == true },
            // A Start Page is a page of its own with nothing to load again.
            hasActivePage: { page().map { $0.live.displayURL != nil || $0.live.isLoading } == true },
            activeURL: { page()?.live.displayURL },
            clearCookiesAndReload: { commands?.perform(.clearSiteCookies) }
        )
    }
}
