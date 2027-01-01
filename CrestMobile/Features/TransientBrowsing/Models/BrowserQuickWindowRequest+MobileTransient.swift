import Foundation

extension BrowserQuickWindowRequest: MobileBrowserTransientRequest {
    // MARK: - Variables

    var isQuickWindow: Bool { true }
    var accessibilityLabel: LocalizedStringResource { "Quick Window" }
    var accessibilityIdentifier: String { BrowserMobileAccessibilityID.quickWindowOverlay }
    var previewSystemImage: String { "sparkle.magnifyingglass" }

    var overlayVocabulary: BrowserTransientOverlayVocabulary { .quickWindow }

    // MARK: - Actions - Presentation

    func motionState(in coordinator: BrowserTransientBrowsingCoordinator) -> BrowserPeekMotionState? {
        nil
    }

    func isSelected(in browser: BrowserStore) -> Bool {
        true
    }

    func makeIconFollower(for overlay: MobileBrowserTransientOverlayModel) -> BrowserPeekIconFollower? { nil }

    func turnBackIcon(in coordinator: BrowserTransientBrowsingCoordinator) {}

    func dismiss(from coordinator: BrowserTransientBrowsingCoordinator) {
        coordinator.dismissQuickWindow(self)
    }

    func close(
        intoLanding landingPoint: @MainActor () -> CGPoint?, in coordinator: BrowserTransientBrowsingCoordinator
    ) async {
        dismiss(from: coordinator)
    }

    /// The Quick Window goes to the Space, where its page opens again.
    func selectLockedSpace(
        _ assignment: BrowserSpaceRuntimeAssignment,
        on overlay: MobileBrowserTransientOverlayModel
    ) {
        overlay.window.move(to: assignment)
    }

    // MARK: - Actions - Page

    func makePageLease(
        at url: URL, in space: SpaceModel, from pages: MobileBrowserPageStore, for window: BrowserTransientWindow,
        shownBy coordinator: BrowserTransientBrowsingCoordinator
    ) -> MobileBrowserTransientPageLease? {
        pages.makeTransientPageLease(
            url: url, in: space, onUserActivity: { [weak window] in window?.useWhileActive() },
            onDownloadOnlyNavigation: { [weak coordinator] in coordinator?.dismissQuickWindow(self) })
    }
}
