import Foundation

/// The browser and pages a Quick Window promotes into, and whether its live
/// page can move there.
struct BrowserQuickWindowBrowsingContext {
    // MARK: - Variables

    let browser: BrowserStore
    let pages: BrowserPagePool
    let supportsLivePagePromotion: Bool

    // MARK: - Initializers

    init(browser: BrowserStore, pages: BrowserPagePool, supportsLivePagePromotion: Bool) {
        self.browser = browser
        self.pages = pages
        self.supportsLivePagePromotion = supportsLivePagePromotion
    }

    /// The context `request` opens in: its window's, or the shared workspace's,
    /// which is `browser` and `pages`, when it names none or one that closed.
    /// Nil when its Space no longer exists there, or when the closed window
    /// hosted the page it shows.
    @MainActor
    init?(
        for request: BrowserQuickWindowRequest, browser: BrowserStore, pages: BrowserPagePool,
        pagePoolRegistry: BrowserPagePoolRegistry
    ) {
        let runtime = request.targetWindowID.flatMap(pagePoolRegistry.runtime(for:))
        if runtime == nil, request.targetWindowID != nil, request.openedPageID != nil { return nil }
        // Blank windows own disposable tabs. A Quick Window opened from one
        // promotes into the shared workspace, never back into that blank window.
        if let runtime, !runtime.browser.isTemporaryWorkspace {
            self.init(browser: runtime.browser, pages: runtime.pages, supportsLivePagePromotion: true)
        } else {
            self.init(browser: browser, pages: pages, supportsLivePagePromotion: false)
        }
        guard self.browser.spaceModel(matching: request.assignment) != nil else { return nil }
    }
}
