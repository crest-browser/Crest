import Foundation
import SwiftUI

/// A Peek or a Quick Window the mobile overlay presents. Each request says
/// how it is shown, and what dismissing it and selecting another Space do, so the overlay asks the request instead of asking
/// which one it is.
@MainActor
protocol MobileBrowserTransientRequest: Equatable, Sendable {
    var id: UUID { get }
    var url: URL { get }
    var spaceID: UUID { get }
    var spaceAssignment: BrowserSpaceRuntimeAssignment { get }
    var sourcePresentation: BrowserPeekSourcePresentation? { get }
    var isQuickWindow: Bool { get }
    var accessibilityLabel: LocalizedStringResource { get }
    var accessibilityIdentifier: String { get }
    /// The symbol the overlay's preview shows for this request.
    var previewSystemImage: String { get }

    /// What this shell calls the shared overlay presenting this request.
    ///
    /// One card serves both, so the words are the only thing that separates a
    /// Peek from a Quick Window here. The restore button stays neutral because
    /// what it brings back is the page, under either name.
    var overlayVocabulary: BrowserTransientOverlayVocabulary { get }

    func motionState(in coordinator: BrowserTransientBrowsingCoordinator) -> BrowserPeekMotionState?
    func isSelected(in browser: BrowserStore) -> Bool

    /// What finds the icon of the site the request shows, for the tab it
    /// opened from; nil when it has none.
    func makeIconFollower(for overlay: MobileBrowserTransientOverlayModel) -> BrowserPeekIconFollower?

    /// Turns the icon that tab shows back as the card starts to leave.
    func turnBackIcon(in coordinator: BrowserTransientBrowsingCoordinator)

    /// Takes the request off screen, which closes it in the core.
    func dismiss(from coordinator: BrowserTransientBrowsingCoordinator)

    /// Closes the card into its background tab once `landingPoint` finds that
    /// tab on screen, normalized against the overlay's surface, or closes it
    /// where the request has no such motion.
    func close(
        intoLanding landingPoint: @MainActor () -> CGPoint?, in coordinator: BrowserTransientBrowsingCoordinator
    ) async

    /// A lease on a new page at `url` in `space` for `window`, which
    /// `coordinator` shows.
    func makePageLease(
        at url: URL, in space: SpaceModel, from pages: MobileBrowserPageStore, for window: BrowserTransientWindow,
        shownBy coordinator: BrowserTransientBrowsingCoordinator
    ) -> MobileBrowserTransientPageLease?

    func selectLockedSpace(_ assignment: BrowserSpaceRuntimeAssignment, on overlay: MobileBrowserTransientOverlayModel)
}

extension MobileBrowserTransientRequest {
    // MARK: - Actions - Identity

    /// Whether `other` is this same request.
    nonisolated func matches(_ other: any MobileBrowserTransientRequest) -> Bool {
        (other as? Self) == self
    }
}
