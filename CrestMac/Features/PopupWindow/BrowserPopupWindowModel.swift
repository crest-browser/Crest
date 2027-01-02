import AppKit

/// A popup owns one engine-created page for its whole lifetime. Closing it
/// releases the page without archiving it or replaying the sign-in URL.
@MainActor
final class BrowserPopupWindowModel: BrowserMacActionPerformer {
    // MARK: - Variables

    let lease: BrowserTransientPageLease
    let initialURL: URL
    weak var window: BrowserMacWindow?

    var page: BrowserPage? { lease.page }
    override var shownPage: BrowserPage? { page }
    override var nativeWindow: NSWindow? { window }
    override var sourceWindowID: UUID? { nil }

    var space: SpaceModel? {
        guard let space = browser.spaceModel(matching: lease.assignment), !spaceAccess.isLocked(space)
        else { return nil }
        return space
    }

    var title: String {
        guard space != nil else { return "" }
        return BrowserWindowTitle.resolve(page: page, storedTitle: nil, url: initialURL, fallback: "")
    }

    var siteControl: BrowserSiteControlConfiguration? {
        guard let page, page.live.displayURL != nil, let space else { return nil }
        return BrowserSiteControlConfiguration(
            page: page, space: space, selectedTabID: nil,
            presentationChanged: { _ in }, contextMenuPresentationChanged: { _ in })
    }

    var commands: BrowserCommandActions {
        BrowserCommandActions(
            browser: browser, pages: pages, chrome: chrome, windows: windows, spaceAccess: spaceAccess,
            isInBrowserWindow: false, standalonePage: page, windowsInFront: [.popupWindow])
    }

    lazy var closeGate = BrowserWindowCloseGate(core: browser.core) { [weak self] in
        guard let page = self?.page else { return nil }
        return PrepareToClosePages(requestID: UUID(), pageIDs: [page.corePage.id])
    }

    // MARK: - Initializers

    init(
        lease: BrowserTransientPageLease, url: URL, pages: BrowserPagePool,
        windows: BrowserMacWindows, spaceAccess: BrowserSpaceAccessController
    ) {
        self.lease = lease
        initialURL = url
        super.init(
            browser: pages.browser, pages: pages, chrome: BrowserChromeState(sidebarIsPresented: false),
            windows: windows, spaceAccess: spaceAccess)
        browser.core.follow(TransientPageClosed.self, owner: self) { [weak self] closed in
            guard self?.lease.pageID == closed.pageID else { return }
            Task { @MainActor [weak self] in self?.window?.closeAfterApproval() }
        }
    }

    // MARK: - Actions - Page commands

    override func page(_ id: UUID) -> BrowserPage? {
        lease.pageID == id ? page : nil
    }

    override func openNextExtension(_ value: OpenNextExtension) {
        openNextExtension(in: space, page: page)
    }
}
