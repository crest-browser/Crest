import Foundation

extension BrowserSidebarNavigationPort {
    /// Binds the sidebar's navigation strip to the compact shell's page
    /// actions.
    ///
    /// The compact shell's page port serves the whole compact chrome, and the
    /// strip is only one of its readers. This narrows it to the few questions the strip
    /// actually asks, so the shared strip never sees the rest.
    ///
    /// The actions are optional because the compact shell has no page at all
    /// between tabs. Absent, every question answers the way an empty strip
    /// needs it to.
    init(pageActions: MobileSelectedPageActionPort?, browser: BrowserStore, showHistory: @escaping () -> Void) {
        self.init(
            canGoBack: { pageActions?.canGoBack == true },
            canGoForward: { pageActions?.canGoForward == true },
            historyMenu: { browser.historyMenu($0, of: pageActions?.activePage, in: browser.windowID) },
            goBack: { pageActions?.goBack() },
            goForward: { pageActions?.goForward() },
            goToHistoryEntry: { entry in
                guard pageActions?.activePage?.corePage.id == entry.pageID else { return }
                browser.goToHistoryEntry(entry, in: browser.windowID)
            },
            showHistory: showHistory,
            isLoading: { pageActions?.activePage?.live.isLoading == true },
            // A Start Page is a page of its own with nothing to load again.
            hasActivePage: { pageActions?.activeURL != nil || pageActions?.activePage?.live.isLoading == true },
            activeURL: { pageActions?.activeURL },
            reloadOrStop: { pageActions?.reloadOrStop() },
            reload: { pageActions?.reload() },
            reloadFromOrigin: { pageActions?.reloadFromOrigin() },
            clearCookiesAndReload: {
                await pageActions?.clearSiteData(.siteData)
            }
        )
    }
}
