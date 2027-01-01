import Foundation
import Observation
import UIKit

/// The card a Peek or Quick Window shows on iPhone and iPad: how it opens and
/// leaves, over the page the core opened for it.
@Observable
@MainActor
final class MobileBrowserTransientOverlayModel {
    // MARK: - Variables

    let request: any MobileBrowserTransientRequest
    /// What the core opened for the request, which holds its page.
    let window: BrowserTransientWindow

    /// What the card shows while it closes into its background tab, the live
    /// page having already moved there.
    private(set) var departingSnapshot: UIImage?

    @ObservationIgnored let browser: BrowserStore
    @ObservationIgnored let pages: MobileBrowserPageStore
    @ObservationIgnored let coordinator: BrowserTransientBrowsingCoordinator
    @ObservationIgnored private let didPromote: () -> Void
    /// Finds the icon the tab a Peek opened from shows for it, or nil for a
    /// Quick Window, which has no such tab.
    @ObservationIgnored private(set) lazy var iconFollower = request.makeIconFollower(for: self)

    /// The Space the overlay browses, as the read model holds it.
    var spaceModel: SpaceModel? { window.space }

    var page: MobileBrowserPage? { window.page }

    var motionState: BrowserPeekMotionState? { request.motionState(in: coordinator) }

    var isSelected: Bool { request.isSelected(in: browser) }

    var isClosingIntoBackgroundTab: Bool {
        window.isKept && motionState?.returnsToSource == true
    }

    // MARK: - Initializers

    init(
        request: any MobileBrowserTransientRequest,
        window: BrowserTransientWindow,
        browser: BrowserStore,
        pages: MobileBrowserPageStore,
        coordinator: BrowserTransientBrowsingCoordinator,
        didPromote: @escaping () -> Void = {}
    ) {
        self.request = request
        self.window = window
        self.browser = browser
        self.pages = pages
        self.coordinator = coordinator
        self.didPromote = didPromote
    }

    // MARK: - Actions - Page

    /// Shows the page, answering whether there is one to show.
    @discardableResult
    func preparePage(isActive: Bool) -> Bool {
        let isShown = window.show(isActive: isActive && isSelected) { [request, pages, window, coordinator] in
            request.makePageLease(at: $0, in: $1, from: pages, for: window, shownBy: coordinator)
        }
        // The core refused the page of a Space it may show.
        if !isShown, spaceModel?.isLocked == false { dismiss() }
        return isShown
    }

    func setActive(_ isActive: Bool) {
        window.setActive(isActive && isSelected)
    }

    // MARK: - Actions - Keeping the Page

    /// Keeps the page as a tab of `destinationAssignment`'s Space and shows it.
    @discardableResult
    func promote(to destinationAssignment: BrowserSpaceRuntimeAssignment) -> Bool {
        guard keepPage(in: destinationAssignment, shows: true) != nil else { return false }
        dismiss()
        didPromote()
        return true
    }

    /// Keeps the page as a tab of `destinationAssignment`'s Space behind the
    /// one on screen, so the person stays on the page they opened it from.
    @discardableResult
    func promoteInBackground(to destinationAssignment: BrowserSpaceRuntimeAssignment) -> Bool {
        guard keepPage(in: destinationAssignment, shows: false) != nil else { return false }
        dismiss()
        BrowserNoticeCenter.shared.post(.openedInBackgroundTab)
        return true
    }

    /// Keeps the page at the tap, so the tap is never lost, then closes the
    /// card into where `normalizedLandingCenter` places the new tab on
    /// screen, or lets it go where nothing does.
    func closeIntoBackgroundTab(
        _ destinationAssignment: BrowserSpaceRuntimeAssignment,
        normalizedLandingCenter: @escaping @MainActor (UUID) -> CGPoint?
    ) {
        guard let page else { return }
        // Drawn before the page moves, while the card still shows it.
        let snapshot = page.captureViewport()
        guard let kept = keepPage(in: destinationAssignment, shows: false) else { return }
        BrowserNoticeCenter.shared.post(.openedInBackgroundTab)
        guard let tabID = kept.tabID else {
            dismiss()
            return
        }
        departingSnapshot = snapshot
        Task { [weak self] in
            guard let self else { return }
            await request.close(intoLanding: { normalizedLandingCenter(tabID) }, in: coordinator)
        }
    }

    /// Removes a card that has closed into its background tab, whose tab
    /// already holds the page.
    func finishClosingIntoBackgroundTab() {
        guard isClosingIntoBackgroundTab else { return }
        dismiss()
    }

    private func keepPage(
        in destination: BrowserSpaceRuntimeAssignment, shows: Bool
    ) -> BrowserTransientWindow.KeptPage? {
        guard page != nil,
            let kept = window.keep(
                in: destination, of: browser, shows: shows, adoptPage: { pages.adoptTransientPage($0, as: $1, in: $2) })
        else { return nil }
        if !kept.movedLivePage { pages.select() }
        return kept
    }

    // MARK: - Actions - Presentation

    func selectLockedSpace(_ assignment: BrowserSpaceRuntimeAssignment) {
        request.selectLockedSpace(assignment, on: self)
    }

    /// Takes the card off screen. The core archives a Quick Window's page.
    func dismiss() {
        request.dismiss(from: coordinator)
    }

    /// The card is on its way out, and `dismiss` follows once it has gone.
    func beginDismissal() {
        request.turnBackIcon(in: coordinator)
    }
}
