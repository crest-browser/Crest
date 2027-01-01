import Foundation

extension BrowserPeekRequest: MobileBrowserTransientRequest {
    // MARK: - Variables

    var isQuickWindow: Bool { false }
    var accessibilityLabel: LocalizedStringResource { "Peek from \(sourceTitle)" }
    var accessibilityIdentifier: String { BrowserMobileAccessibilityID.peekOverlay }
    var previewSystemImage: String { "eye" }

    var overlayVocabulary: BrowserTransientOverlayVocabulary { .peek }

    // MARK: - Actions - Presentation

    func motionState(in coordinator: BrowserTransientBrowsingCoordinator) -> BrowserPeekMotionState? {
        coordinator.motionState(for: self)
    }

    func makeIconFollower(for overlay: MobileBrowserTransientOverlayModel) -> BrowserPeekIconFollower? {
        BrowserPeekIconFollower(
            request: self, browser: overlay.browser, coordinator: overlay.coordinator,
            page: { [weak overlay] in overlay?.page?.corePage })
    }

    func turnBackIcon(in coordinator: BrowserTransientBrowsingCoordinator) {
        coordinator.turnBackIcon(of: self)
    }

    func dismiss(from coordinator: BrowserTransientBrowsingCoordinator) {
        coordinator.dismissPeek(self)
    }

    func close(
        intoLanding landingPoint: @MainActor () -> CGPoint?, in coordinator: BrowserTransientBrowsingCoordinator
    ) async {
        await coordinator.closePeek(self, intoLanding: landingPoint)
    }

    func selectLockedSpace(
        _ assignment: BrowserSpaceRuntimeAssignment,
        on overlay: MobileBrowserTransientOverlayModel
    ) {
        guard let candidate = overlay.browser.spaceModel(matching: assignment),
            !candidate.isLocked,
            overlay.coordinator.dismissPeek(self)
        else { return }
        overlay.browser.selectSpace(assignment.spaceID)
    }

    // MARK: - Actions - Page

    func makePageLease(
        at url: URL, in space: SpaceModel, from pages: MobileBrowserPageStore, for window: BrowserTransientWindow,
        shownBy coordinator: BrowserTransientBrowsingCoordinator
    ) -> MobileBrowserTransientPageLease? {
        pages.makePeekPageLease(
            request: self, in: space,
            onDownloadOnlyNavigation: { [weak coordinator] in coordinator?.dismissPeek(self) })
    }
}
