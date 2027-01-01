import Foundation
import Observation

/// The Peeks a browser window shows, and on iPhone and iPad its Quick Window:
/// how their cards move, and what each tab shows on its icon meanwhile. Which
/// one makes way for another, and when one goes, is the core's.
@Observable
@MainActor
final class BrowserTransientBrowsingCoordinator {
    // MARK: - Types

    private struct PeekPresentation: Equatable {
        let request: BrowserPeekRequest
        var phase: BrowserPeekPresentationPhase
        var motion: BrowserPeekMotionState?
        /// The peeked site's icon, which may be known before the Peek is let
        /// go and its tab shows it.
        var icon: FaviconAssets.Image?
        /// Whether the peeked page came to rest without an icon.
        var lacksIcon = false
    }

    // MARK: - Static Variables

    /// How many times a card closing into its background tab looks for that
    /// tab on screen, which layout places a pass or two after the tab.
    private static let landingLookupAttempts = 6
    /// How long each of those waits is: about a frame.
    private static let landingLookupInterval: Duration = .milliseconds(16)

    // MARK: - Variables

    @ObservationIgnored let browser: BrowserStore
    /// What each request shown here holds open, by request.
    @ObservationIgnored private var windows = [UUID: BrowserTransientWindow]()
    private var peeks: [PeekPresentation] {
        get { observed(\.peeksStorage, as: \.peeks) }
        set {
            publish(newValue, into: \.peeksStorage, as: \.peeks)
            followPeeks()
        }
    }
    @ObservationIgnored private var peeksStorage = [PeekPresentation]()
    /// The Peek each tab shows on its icon: a committed one, or one whose icon
    /// is still leaving. Observed separately from `peeks` so link-drag motion
    /// updates do not redraw sidebar rows.
    private var tabPeeks: [BrowserTabRuntimeAssignment: BrowserTabPeek] {
        get { observed(\.tabPeeksStorage, as: \.tabPeeks) }
        set { publish(newValue, into: \.tabPeeksStorage, as: \.tabPeeks) }
    }
    @ObservationIgnored private var tabPeeksStorage = [BrowserTabRuntimeAssignment: BrowserTabPeek]()
    var peekRequests: [BrowserPeekRequest] { peeks.map(\.request) }
    var peekRequest: BrowserPeekRequest? { peeks.last?.request }
    private(set) var quickWindowRequest: BrowserQuickWindowRequest?

    /// Whether a Quick Window, or a Peek from the tab `browser` shows, covers
    /// its page.
    func coversShownPage(in browser: BrowserStore) -> Bool {
        quickWindowRequest != nil || peekRequests.contains { $0.isSelected(in: browser) }
    }

    // MARK: - Initializers

    init(browser: BrowserStore) {
        self.browser = browser
    }

    // MARK: - Actions - Windows

    /// What the request `id` names holds open, or nil once it left the screen.
    func window(for id: UUID) -> BrowserTransientWindow? { windows[id] }

    /// Holds `window` until the core closes it. A page the person kept stays
    /// until its card has gone.
    private func hold(_ window: BrowserTransientWindow) {
        windows[window.id] = window
        window.didClose = { [weak self, id = window.id] in self?.forget(id) }
    }

    /// Closes what the request `id` names holds open, and takes it off screen.
    private func close(_ id: UUID) {
        windows[id]?.close()
        forget(id)
    }

    private func forget(_ id: UUID) {
        guard windows.removeValue(forKey: id) != nil else { return }
        peeks.removeAll { $0.request.id == id }
        if quickWindowRequest?.id == id { quickWindowRequest = nil }
    }

    // MARK: - Actions - Peek

    func presentationPhase(for request: BrowserPeekRequest) -> BrowserPeekPresentationPhase? {
        peeks.first { $0.request == request }?.phase
    }

    func motionState(for request: BrowserPeekRequest) -> BrowserPeekMotionState? {
        peeks.first { $0.request == request }?.motion
    }

    func handleLinkDrag(_ event: any BrowserPeekInteractionEvent) {
        event.apply(to: self)
    }

    func presentPeek(_ request: BrowserPeekRequest) {
        beginPeekDrag(request, state: .opening(from: request.sourcePresentation))
        commitPeek(request)
    }

    /// Shows `request` at its link, `motion` saying how far a drag has pulled
    /// it out, in place of a Peek still at its own link.
    func stagePeek(_ request: BrowserPeekRequest, motion: BrowserPeekMotionState? = nil) {
        for peek in peeks where peek.phase == .staged || peek.request.id == request.id { close(peek.request.id) }
        guard
            let window = BrowserTransientWindow(
                id: request.id, showing: request.url, in: request.assignment, presentation: .peek, browser: browser,
                windowID: browser.windowID, over: request.sourceTabID)
        else { return }
        hold(window)
        peeks.append(PeekPresentation(request: request, phase: .staged, motion: motion))
    }

    func commitPeek(_ request: BrowserPeekRequest) {
        guard let index = peeks.firstIndex(where: { $0.request == request && $0.phase == .staged }) else { return }
        peeks[index].phase = .committed
    }

    func cancelStagedPeek(id: UUID) {
        if peeks.contains(where: { $0.request.id == id && $0.phase == .staged }) { close(id) }
    }

    func beginPeekDrag(_ request: BrowserPeekRequest, state: BrowserPeekMotionState) {
        stagePeek(request, motion: state)
    }

    func updatePeekDrag(id: UUID, state: BrowserPeekMotionState) {
        guard let index = peeks.firstIndex(where: { $0.request.id == id && $0.phase == .staged }),
            peeks[index].motion != nil
        else { return }
        peeks[index].motion = state
        if state.releasedAt != nil && !state.returnsToSource { peeks[index].phase = .committed }
    }

    /// Starts `request`'s card closing back into its link; the shell
    /// dismisses it once the card has landed. A card already on its way
    /// back keeps going rather than starting over. False when it is not
    /// shown.
    @discardableResult
    func closePeekIntoSource(_ request: BrowserPeekRequest) -> Bool {
        let source = BrowserPeekSourcePresentation.resolved(request.sourcePresentation)
        return closePeek(request, into: CGPoint(x: source.normalizedTouchX, y: source.normalizedTouchY))
    }

    /// Starts `request`'s card closing into `point`, normalized against the
    /// surface, as `closePeekIntoSource` does into its link.
    @discardableResult
    func closePeek(_ request: BrowserPeekRequest, into point: CGPoint) -> Bool {
        guard let index = peeks.firstIndex(where: { $0.request == request }) else { return false }
        guard peeks[index].motion?.returnsToSource != true else { return true }
        peeks[index].motion = .closing(into: point)
        return true
    }

    /// Starts `request`'s card closing into its background tab once
    /// `landingPoint` finds that tab on screen, normalized against the
    /// surface, or dismisses the card where it never does.
    // Sidebar row frames are deliberately unobserved, so the card looks
    // rather than waits to be told.
    func closePeek(_ request: BrowserPeekRequest, intoLanding landingPoint: @MainActor () -> CGPoint?) async {
        for _ in 0..<Self.landingLookupAttempts {
            guard isPresentingPeek(request) else { return }
            if let point = landingPoint() {
                closePeek(request, into: point)
                return
            }
            try? await Task.sleep(for: Self.landingLookupInterval)
        }
        dismissPeek(request)
    }

    func isPresentingPeek(_ request: BrowserPeekRequest) -> Bool {
        peeks.contains { $0.request == request }
    }

    // MARK: - Actions - Tab icons

    /// The Peek the tab `assignment` names shows on its icon, or nil.
    func tabPeek(for assignment: BrowserTabRuntimeAssignment) -> BrowserTabPeek? {
        tabPeeks[assignment]
    }

    /// Shows `icon` as the site `request` peeks at, or that it has none.
    func showIcon(_ icon: FaviconAssets.Image?, for request: BrowserPeekRequest) {
        guard let index = peeksStorage.firstIndex(where: { $0.request.id == request.id }) else { return }
        var peek = peeksStorage[index]
        peek.icon = icon
        peek.lacksIcon = icon == nil
        peeks[index] = peek
    }

    /// Turns `request`'s icon back while its card is still on its way out, for
    /// a shell that dismisses the Peek only once the card has gone.
    func turnBackIcon(of request: BrowserPeekRequest) {
        let tab = BrowserTabRuntimeAssignment(tabID: request.sourceTabID, in: request.assignment)
        guard let peek = tabPeeksStorage[tab], peek.requestID == request.id, !peek.isClosing else { return }
        turnBack(tab, of: peek.requestID)
    }

    /// Brings each tab's Peek up to date with the Peeks there are now: one let
    /// go of sets off, and one closing or gone turns back.
    private func followPeeks() {
        let pace = BrowserPeekPace.tabIcon
        var next = tabPeeksStorage
        var open = Set<UUID>()
        for peek in peeksStorage where peek.phase == .committed && peek.motion?.returnsToSource != true {
            let tab = BrowserTabRuntimeAssignment(tabID: peek.request.sourceTabID, in: peek.request.assignment)
            open.insert(peek.request.id)
            if next[tab]?.requestID != peek.request.id {
                next[tab] = BrowserTabPeek(requestID: peek.request.id, startedAt: peek.motion?.releasedAt ?? .now)
            }
            next[tab]?.icon = peek.icon
            next[tab]?.lacksIcon = peek.lacksIcon
        }
        for (tab, peek) in next where !open.contains(peek.requestID) && !peek.isClosing {
            next[tab]?.close(at: .now, pace: pace)
            forgetTabPeek(peek.requestID, of: tab, after: pace.settlingDuration)
        }
        guard next != tabPeeksStorage else { return }
        tabPeeks = next
    }

    private func turnBack(_ tab: BrowserTabRuntimeAssignment, of requestID: UUID) {
        let pace = BrowserPeekPace.tabIcon
        tabPeeks[tab]?.close(at: .now, pace: pace)
        forgetTabPeek(requestID, of: tab, after: pace.settlingDuration)
    }

    /// Lets go of a Peek's icon once it has left.
    private func forgetTabPeek(_ requestID: UUID, of tab: BrowserTabRuntimeAssignment, after delay: TimeInterval) {
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard self?.tabPeeksStorage[tab]?.requestID == requestID else { return }
            self?.tabPeeks[tab] = nil
        }
    }

    @discardableResult
    func dismissPeek(_ request: BrowserPeekRequest) -> Bool {
        guard isPresentingPeek(request) else { return false }
        close(request.id)
        return true
    }

    /// Closes every Peek.
    func dismissPeek() {
        for peek in peeks { close(peek.request.id) }
    }

    // MARK: - Actions - Quick Window

    func presentQuickWindow(_ request: BrowserQuickWindowRequest) {
        guard
            let window = BrowserTransientWindow(
                id: request.id, showing: request.initialURL, in: request.assignment, presentation: .quickWindow,
                browser: browser, windowID: browser.windowID)
        else { return }
        hold(window)
        quickWindowRequest = request
    }

    func dismissQuickWindow() {
        if let quickWindowRequest { close(quickWindowRequest.id) }
    }

    /// Closes the Quick Window `request` opened, unless another took its place.
    func dismissQuickWindow(_ request: BrowserQuickWindowRequest) {
        if quickWindowRequest?.id == request.id { dismissQuickWindow() }
    }
}

extension BrowserTransientBrowsingCoordinator: BrowserStoreFirstObservable {}
