import Foundation
import Observation

/// A Quick Window on the Mac: what its toolbar, palette and page ask of the
/// window the core opened for it, and the downloads its corner shows.
@Observable
@MainActor
final class BrowserQuickWindowModel {
    // MARK: - Variables

    let request: BrowserQuickWindowRequest
    /// What the core opened for the Quick Window, which holds its page.
    let window: BrowserTransientWindow
    /// The downloads started on the window's page, shown as cards in its
    /// corner, since a Quick Window has no sidebar for them to fly to.
    let downloadTray = BrowserMacDownloadTrayState()

    /// Whether the window may close when the person asks: the core asks the
    /// page it shows first, since the page goes with it.
    @ObservationIgnored private(set) lazy var closeGate = BrowserWindowCloseGate(core: browser.core) { [weak self] in
        self?.closingRequest
    }

    @ObservationIgnored let browser: BrowserStore
    @ObservationIgnored let pages: BrowserPagePool?
    @ObservationIgnored private let supportsLivePagePromotion: Bool
    /// What the person typed for the first page, until it goes there.
    @ObservationIgnored private var paletteInput: String?
    /// Whether the window opens its pages itself, as every one does but the
    /// first of a window a page asked for, which the core opened.
    @ObservationIgnored private var opensOwnPage: Bool

    var assignment: BrowserSpaceRuntimeAssignment { window.assignment }

    /// The Space the Quick Window browses, as the read model holds it.
    var spaceModel: SpaceModel? { window.space }

    /// The Spaces the Quick Window may move to or unlock: none being deleted, and
    /// none locked but its own.
    var availableSpaceModels: [SpaceModel] {
        browser.availableSpaces.filter { $0.id == assignment.spaceID || !$0.isLocked }
    }

    var page: BrowserPage? { window.page }

    /// What the address field shows while nobody types in it: where the page
    /// is, or is heading, as the core resolves it.
    var address: String { (page?.live.displayURL ?? window.url)?.absoluteString ?? "" }

    /// The window's title: its page's, unless its Space is locked.
    var title: String {
        let fallback = String(localized: "Quick Window")
        guard let spaceModel, !spaceModel.isLocked else { return fallback }
        return BrowserWindowTitle.resolve(
            page: page, storedTitle: window.storedTitle, url: window.url, fallback: fallback)
    }

    /// What a person's close asks the core: whether the page the window shows
    /// may go, unless the window closed already, as when its page moved to a
    /// tab.
    private var closingRequest: PrepareToClosePages? {
        guard window.isOpen, let page else { return nil }
        return PrepareToClosePages(requestID: UUID(), pageIDs: [page.corePage.id])
    }

    // MARK: - Initializers

    init(
        request: BrowserQuickWindowRequest, window: BrowserTransientWindow, pages: BrowserPagePool?,
        supportsLivePagePromotion: Bool
    ) {
        self.request = request
        self.window = window
        browser = window.browser
        self.pages = pages
        self.supportsLivePagePromotion = supportsLivePagePromotion
        paletteInput = request.paletteFallbackInput
        opensOwnPage = request.openedPageID == nil
        browser.core.follow(DownloadStarted.self, owner: self) { [weak self] in self?.downloadStarted($0) }
    }

    // MARK: - Actions - Page

    /// Whether the window shows what `request` asks for: the same address in
    /// the same Space, except for a popup window's, which is one of its own.
    func shows(_ request: BrowserQuickWindowRequest) -> Bool {
        guard self.request.openedPageID == nil, request.openedPageID == nil, let url = request.initialURL else {
            return self.request.id == request.id
        }
        return window.url == url && assignment == request.assignment
    }

    func preparePage(isActive: Bool) {
        let isShown = window.show(isActive: isActive) { [unowned self] url, space in
            // A window a page asked for shows the page the core opened for it,
            // and never another in its place.
            opensOwnPage ? makePage(at: url, in: space) : takeOpenedPage(url, in: space)
        }
        // A window a page asked for closes once that page went.
        if !isShown, request.openedPageID != nil, spaceModel?.isLocked == false { window.close() }
    }

    /// Opens `url` in the Quick Window's page, answering whether it did.
    @discardableResult
    func open(_ url: URL, isActive: Bool, fallbackInput: String? = nil) -> Bool {
        paletteInput = fallbackInput
        defer { paletteInput = nil }
        return window.open(
            url, isActive: isActive,
            navigate: { page in
                fallbackInput.map(page.corePage.navigate(to:)) ?? page.corePage.load(url)
            },
            makeLease: { [unowned self] in makePage(at: $0, in: $1) })
    }

    /// The page the core opened for a window a page asked for, which keeps
    /// its opener.
    private func takeOpenedPage(_ url: URL, in space: SpaceModel) -> BrowserTransientPageLease? {
        guard let openedPageID = request.openedPageID else { return nil }
        opensOwnPage = true
        return pages?.makePopupWindowLease(
            for: openedPageID, url: url, in: space, onUserActivity: window.useWhileActive)
    }

    private func makePage(at url: URL, in space: SpaceModel) -> BrowserTransientPageLease? {
        defer { paletteInput = nil }
        return pages?.makeTransientPageLease(
            url: url, in: space, onUserActivity: window.useWhileActive, paletteFallbackInput: paletteInput)
    }

    /// A download started on this Quick Window's page, which shows its card.
    private func downloadStarted(_ started: DownloadStarted) {
        guard window.isOpen, window.lease?.pageID == started.pageID else { return }
        downloadTray.show(started.downloadID)
    }

    // MARK: - Actions - Keeping the Page

    /// Keeps the page as a tab of the Space `assignment` names, in the browser
    /// window of `destination`, or else the one the Quick Window opened from.
    @discardableResult
    func promote(
        to assignment: BrowserSpaceRuntimeAssignment, in destination: BrowserQuickWindowBrowsingContext? = nil
    ) -> Bool {
        guard let pages = destination?.pages ?? pages else { return false }
        let movesLivePage = destination?.supportsLivePagePromotion ?? supportsLivePagePromotion
        guard
            window.keep(
                in: assignment, of: destination?.browser ?? browser, shows: true,
                adoptPage: { movesLivePage && pages.adoptTransientPage($0, as: $1, in: $2) }) != nil
        else { return false }
        pages.select()
        return true
    }

    // MARK: - Actions - Commands

    /// The commands as they run in this Quick Window, on the page it shows,
    /// or nil while it shows none.
    func commands(chrome: BrowserChromeState?, windows: BrowserMacWindows?) -> BrowserCommandActions? {
        guard let chrome, let pages, let page else { return nil }
        return BrowserCommandActions(
            browser: browser, pages: pages, chrome: chrome, windows: windows, isInBrowserWindow: false,
            targetWindowID: request.targetWindowID, quickWindowPage: page, windowsInFront: [.quickWindow])
    }
}
