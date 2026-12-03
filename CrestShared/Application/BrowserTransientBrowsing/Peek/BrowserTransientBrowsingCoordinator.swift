import Foundation
import Observation

@Observable
@MainActor
final class BrowserTransientBrowsingCoordinator {
    // MARK: - Types

    private struct PeekPresentation: Equatable {
        let request: BrowserPeekRequest
        var phase: BrowserPeekPresentationPhase
        var motion: BrowserPeekMotionState?
    }

    // MARK: - Static Variables

    /// How many times a card closing into its background tab looks for that
    /// tab on screen, which layout places a pass or two after the tab.
    private static let landingLookupAttempts = 6
    /// How long each of those waits is: about a frame.
    private static let landingLookupInterval: Duration = .milliseconds(16)

    // MARK: - Variables

    private var peeks: [PeekPresentation] {
        get { observed(\.peeksStorage, as: \.peeks) }
        set { publish(newValue, into: \.peeksStorage, as: \.peeks) }
    }
    @ObservationIgnored private var peeksStorage = [PeekPresentation]()
    var peekRequests: [BrowserPeekRequest] { peeks.map(\.request) }
    var peekRequest: BrowserPeekRequest? { peeks.last?.request }
    private(set) var quickWindowRequest: BrowserQuickWindowRequest?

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

    func stagePeek(_ request: BrowserPeekRequest) {
        peeks.removeAll {
            $0.phase == .staged || $0.request.id == request.id
                || ($0.request.assignment == request.assignment && $0.request.sourceTabID == request.sourceTabID)
        }
        peeks.append(PeekPresentation(request: request, phase: .staged))
        quickWindowRequest = nil
    }

    func commitPeek(_ request: BrowserPeekRequest) {
        guard let index = peeks.firstIndex(where: { $0.request == request && $0.phase == .staged }) else { return }
        peeks[index].phase = .committed
    }

    func cancelStagedPeek(id: UUID) {
        peeks.removeAll { $0.request.id == id && $0.phase == .staged }
    }

    func dismissPeek() {
        peeks.removeAll()
    }

    func beginPeekDrag(_ request: BrowserPeekRequest, state: BrowserPeekMotionState) {
        stagePeek(request)
        peeks[peeks.count - 1].motion = state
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

    @discardableResult
    func dismissPeek(_ request: BrowserPeekRequest) -> Bool {
        guard isPresentingPeek(request) else { return false }
        peeks.removeAll { $0.request == request }
        return true
    }

    /// The Peeks whose source tab left its Space, as `browser` reads it.
    func orphanedPeeks(in browser: BrowserStore) -> [UUID] {
        peeks.filter { !$0.request.hasSource(in: browser) }.map(\.request.id)
    }

    /// Dismisses every Peek whose source tab left its Space.
    func reconcilePeeks(in browser: BrowserStore) {
        peeks.removeAll { !$0.request.hasSource(in: browser) }
    }

    // MARK: - Actions - Quick Window

    func presentQuickWindow(_ request: BrowserQuickWindowRequest) {
        quickWindowRequest = request
        dismissPeek()
    }

    func dismissQuickWindow() {
        quickWindowRequest = nil
    }

    func isPresentingQuickWindow(_ request: BrowserQuickWindowRequest) -> Bool {
        guard let current = quickWindowRequest else { return false }
        return current.hasSamePresentationIdentity(as: request)
    }

    @discardableResult
    func dismissQuickWindow(_ request: BrowserQuickWindowRequest) -> Bool {
        guard isPresentingQuickWindow(request) else { return false }
        dismissQuickWindow()
        return true
    }
}

extension BrowserTransientBrowsingCoordinator: BrowserStoreFirstObservable {}
