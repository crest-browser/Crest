import AppKit
import Observation

@Observable
@MainActor
final class BrowserPeekModel {
    // MARK: - Variables

    let request: BrowserPeekRequest
    /// What the core opened for the Peek, which holds its page.
    let window: BrowserTransientWindow
    /// What the card shows while it closes into its background tab, the live
    /// page having already moved there.
    private(set) var departingSnapshot: NSImage?
    /// The page a background tab already holds, which the card shows until
    /// its picture is in, so the card never blanks in between.
    private(set) var departingPage: BrowserPage?
    @ObservationIgnored let browser: BrowserStore
    @ObservationIgnored let pages: BrowserPagePool?
    @ObservationIgnored let spaceAccess: BrowserSpaceAccessController
    @ObservationIgnored private let coordinator: BrowserTransientBrowsingCoordinator
    /// Finds the icon the tab the Peek opened from shows for it.
    @ObservationIgnored private(set) lazy var iconFollower = BrowserPeekIconFollower(
        request: request, browser: browser, coordinator: coordinator, page: { [weak self] in self?.page?.corePage })

    /// The Space the Peek browses, as the read model holds it.
    var spaceModel: SpaceModel? {
        browser.spaceModel(matching: request.assignment)
    }

    var page: BrowserPage? { window.page }

    var motionState: BrowserPeekMotionState? {
        coordinator.motionState(for: request)
    }

    var isPullStaged: Bool {
        motionState != nil && coordinator.presentationPhase(for: request) == .staged
    }

    var isClosingIntoBackgroundTab: Bool {
        window.isKept && motionState?.returnsToSource == true
    }

    var isSelected: Bool { request.isSelected(in: browser) }

    private var isCurrentRequest: Bool {
        coordinator.isPresentingPeek(request)
    }

    // MARK: - Initializers

    init(
        request: BrowserPeekRequest,
        window: BrowserTransientWindow,
        browser: BrowserStore,
        pages: BrowserPagePool,
        spaceAccess: BrowserSpaceAccessController,
        coordinator: BrowserTransientBrowsingCoordinator
    ) {
        self.request = request
        self.window = window
        self.browser = browser
        self.pages = pages
        self.spaceAccess = spaceAccess
        self.coordinator = coordinator
        browser.core.follow(TransientWindowClosed.self, owner: self) { [weak self] in self?.windowClosed($0) }
    }

    // MARK: - Actions - Pull and Close

    /// Removes a card that has landed: back in its link (a pull let go short
    /// of opening, or a Peek closing), or in its background tab's row, whose
    /// tab already holds the page.
    func finishReturningPull() {
        guard motionState?.returnsToSource == true else { return }
        coordinator.dismissPeek(request)
    }

    /// Closes the Peek back into the link it grew out of, handing focus back
    /// at once; `finishReturningPull` removes it once the card has landed.
    /// False when the card is not shown.
    func closeIntoSource() -> Bool {
        returnFocus()
        return coordinator.closePeekIntoSource(request)
    }

    // MARK: - Actions - Page

    func preparePage(isActive: Bool) {
        guard let pages else { return }
        let isShown = window.show(isActive: isActive && isSelected) { [request, weak coordinator] _, space in
            pages.makePeekPageLease(
                request: request, in: space, onDownloadOnlyNavigation: { coordinator?.dismissPeek(request) })
        }
        // The core refused the page of a Space it may show.
        if !isShown, spaceModel?.isLocked == false { dismiss() }
    }

    func setActive(_ isActive: Bool) {
        window.setActive(isActive && isSelected)
    }

    /// The Peek's page closed itself, as a page another page opened may, or
    /// its engine closed it, which leaves the keyboard to the tab under it.
    private func windowClosed(_ closed: TransientWindowClosed) {
        if closed.id == window.id, closed.reason == .pageClosed { returnFocus() }
    }

    // MARK: - Actions - Keeping the Page

    @discardableResult
    func promote(to destinationAssignment: BrowserSpaceRuntimeAssignment) -> Bool {
        guard keepPage(in: destinationAssignment, shows: true) != nil else { return false }
        coordinator.dismissPeek(request)
        return true
    }

    @discardableResult
    func promoteInBackground(to destinationAssignment: BrowserSpaceRuntimeAssignment) -> Bool {
        guard keepPage(in: destinationAssignment, shows: false) != nil else { return false }
        coordinator.dismissPeek(request)
        browser.interactionObserver?.browserDidOpenBackgroundTab()
        return true
    }

    /// Keeps the page at the click, so the click is never lost.
    func closeIntoBackgroundTab(
        _ destinationAssignment: BrowserSpaceRuntimeAssignment,
        normalizedRowCenter: @escaping @MainActor (UUID) -> CGPoint?
    ) {
        guard let page else { return }
        var snapshotAnswer: NSImage??
        var isKept = false
        var keptTabID: UUID?
        // An engine that refuses the snapshot answers at once, before the
        // page is kept, so whichever of the two comes second closes the card.
        let closeOnceBothAreIn: @MainActor () -> Void = { [weak self] in
            guard let self, let snapshotAnswer, isKept, isCurrentRequest else { return }
            guard let snapshot = snapshotAnswer, let keptTabID else {
                coordinator.dismissPeek(request)
                return
            }
            departingSnapshot = snapshot
            departingPage = nil
            Task { [coordinator, request] in
                await coordinator.closePeek(request, intoLanding: { normalizedRowCenter(keptTabID) })
            }
        }
        // Asked for before the page moves, so it pictures the page as shown.
        page.captureViewport { snapshot in
            snapshotAnswer = .some(snapshot)
            closeOnceBothAreIn()
        }
        departingPage = page
        guard let kept = keepPage(in: destinationAssignment, shows: false) else {
            departingPage = nil
            return
        }
        pages?.returnFocus(fromPeek: page)
        browser.interactionObserver?.browserDidOpenBackgroundTab()
        // Another Space loads the page anew and this one is released, which
        // leaves the card nothing to show while it waits for its picture.
        guard kept.movedLivePage else {
            departingPage = nil
            coordinator.dismissPeek(request)
            return
        }
        isKept = true
        keptTabID = kept.tabID
        closeOnceBothAreIn()
    }

    /// By the core's rule for the same click on a link.
    func opensInBackground(_ click: LinkGesture) -> Bool {
        page?.corePage.selectsOpenedWindow(gesture: click) == false
    }

    private func keepPage(
        in destination: BrowserSpaceRuntimeAssignment, shows: Bool
    ) -> BrowserTransientWindow.KeptPage? {
        guard let pages, page != nil, isCurrentRequest,
            let kept = window.keep(in: destination, of: browser, shows: shows, adoptPage: pages.adoptTransientPage)
        else { return nil }
        pages.select()
        return kept
    }

    // MARK: - Actions - Presentation

    func dismiss() {
        returnFocus()
        coordinator.dismissPeek(request)
    }

    func selectLockedSpace(_ assignment: BrowserSpaceRuntimeAssignment) {
        guard let candidate = browser.spaceModel(matching: assignment),
            !spaceAccess.isLocked(candidate),
            coordinator.dismissPeek(request)
        else { return }
        browser.selectSpace(assignment.spaceID)
    }

    /// Gives the keyboard back to the tab under the Peek when the Peek's page
    /// holds it as the Peek closes.
    private func returnFocus() {
        guard let page else { return }
        pages?.returnFocus(fromPeek: page)
    }
}
