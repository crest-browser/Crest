import Foundation

extension BrowserSidebarNavigationPort {
    /// Binds the navigation controls to the one page `page` answers at call
    /// time, such as a Peek, or the one a Quick Window shows: it trades its
    /// page for another when it changes Space, so the page is read, never
    /// captured. `windowID` is the browser window it lies in, or nil for
    /// a Quick Window. Every navigation first runs `recordActivity`.
    init(
        page: @escaping () -> BrowserPage?, browser: BrowserStore, windowID: UUID?,
        recordActivity: @escaping () -> Void = {},
        showHistory: @escaping () -> Void
    ) {
        self.init(
            canGoBack: { page()?.live.canGoBack == true },
            canGoForward: { page()?.live.canGoForward == true },
            historyMenu: { browser.historyMenu($0, of: page(), in: windowID) },
            goBack: {
                recordActivity()
                page()?.goBack()
            },
            goForward: {
                recordActivity()
                page()?.goForward()
            },
            goToHistoryEntry: { entry in
                recordActivity()
                browser.goToHistoryEntry(entry, in: windowID)
            },
            showHistory: showHistory,
            isLoading: { page()?.live.isLoading == true },
            hasActivePage: { page() != nil },
            activeURL: { page()?.live.displayURL },
            reloadOrStop: {
                recordActivity()
                page()?.performReload(.standard)
            },
            reload: {
                recordActivity()
                page()?.reload()
            },
            reloadFromOrigin: {
                recordActivity()
                page()?.performReload(.fromOrigin)
            },
            clearCookiesAndReload: { await page()?.clearSiteData(.siteData) }
        )
    }
}
