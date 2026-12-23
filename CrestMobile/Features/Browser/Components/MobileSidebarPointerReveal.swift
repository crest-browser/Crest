import SwiftUI
import UIKit

/// Slides an iPad window's hidden sidebar out over the page while a pointer
/// rests at its edge, and puts it away once the pointer leaves it, as the
/// Mac's does. A finger still swipes the sidebar out.
struct MobileSidebarPointerReveal: ViewModifier {
    // MARK: - Variables

    let navigation: MobileBrowserNavigationState
    let sidebarWidth: CGFloat
    /// Whether the sidebar may be out: nothing stands over the page that it
    /// would cover.
    let isAllowed: Bool
    /// Whether what the person is doing in the sidebar, or in the palette over
    /// it, keeps it up, wherever the pointer goes.
    let keepsSidebarVisible: Bool

    @Environment(\.scenePhase) private var scenePhase

    private var appearance: BrowserDeviceAppearanceStore { .shared }

    private var followsPointer: Bool {
        UIDevice.current.userInterfaceIdiom == .pad && scenePhase != .background && isAllowed
            && navigation.regularSidebarPresentation == .collapsed
    }

    // MARK: - Actions - Presentation

    func body(content: Content) -> some View {
        content
            .background {
                if followsPointer {
                    MobileSidebarPointerRegion(
                        sidebarOnRight: appearance.sidebarOnRight,
                        revealWidth: CGFloat(
                            AppearanceNumber.sidebarRevealWidth.bounded(appearance.sidebarRevealWidth)),
                        revealDelay: .milliseconds(
                            AppearanceNumber.sidebarRevealDelay.bounded(appearance.sidebarRevealDelay)),
                        sidebarWidth: BrowserSidebarPresentation.floatingHoverRegionWidth(sidebarWidth: sidebarWidth)
                            + BrowserSidebarPresentation.floating.exitMargin,
                        isRevealed: navigation.isRegularSidebarRevealedByPointer,
                        keepsSidebarVisible: keepsSidebarVisible
                            || navigation.utilityPresentation.isSidebarInteractionActive,
                        setRevealed: navigation.setRegularSidebarRevealedByPointer
                    )
                    .accessibilityHidden(true)
                }
            }
            .onChange(of: followsPointer) { _, followsPointer in
                if !followsPointer { navigation.setRegularSidebarRevealedByPointer(false) }
            }
    }
}

/// Where the pointer brings the sidebar out and where it keeps it out, each
/// measured from the sidebar's side of the window.
private struct MobileSidebarPointerRegion: UIViewRepresentable {
    // MARK: - Variables

    let sidebarOnRight: Bool
    let revealWidth: CGFloat
    let revealDelay: Duration
    /// How much of the window the shown sidebar takes, with the margin past
    /// its edge that still counts as on it.
    let sidebarWidth: CGFloat
    let isRevealed: Bool
    let keepsSidebarVisible: Bool
    let setRevealed: @MainActor (Bool) -> Void

    /// Whether the sidebar is out only for as long as the pointer is on it.
    var dependsOnPointer: Bool { isRevealed && !keepsSidebarVisible }

    // MARK: - Actions - Hosting

    func makeUIView(context: Context) -> MobileSidebarPointerView {
        let view = MobileSidebarPointerView()
        view.region = self
        return view
    }

    func updateUIView(_ view: MobileSidebarPointerView, context: Context) {
        view.region = self
    }
}

/// Follows the pointer across the whole window, so the edge and the sidebar
/// that slides out over it share one hover. It draws nothing and takes no
/// touches from the page or the sidebar.
private final class MobileSidebarPointerView: UIView, UIGestureRecognizerDelegate {
    // MARK: - Static Variables

    /// UIKit can end a hover and start it again as the pointer passes from one
    /// surface to another, so a hover that ends is not yet a pointer that left.
    private static let hoverHandoff: Duration = .milliseconds(150)

    // MARK: - Variables

    var region: MobileSidebarPointerRegion? {
        didSet {
            // The pointer may have left while the sidebar slid out, or while
            // something kept it up.
            if region?.dependsOnPointer == true, oldValue?.dependsOnPointer != true { hideUnlessPointerReturns() }
        }
    }
    /// Where the pointer is in the window, or nil while it is not over it.
    private var pointer: CGPoint?
    private var pendingReveal: Task<Void, Never>?
    private var pendingHide: Task<Void, Never>?
    private lazy var hover: UIHoverGestureRecognizer = {
        let hover = UIHoverGestureRecognizer(target: self, action: #selector(pointerMoved(_:)))
        hover.allowedTouchTypes = [NSNumber(value: UITouch.TouchType.indirectPointer.rawValue)]
        hover.cancelsTouchesInView = false
        hover.delegate = self
        return hover
    }()

    /// Whether a menu, popover, alert or sheet is up over the window. The
    /// sidebar neither comes out under one nor goes away under one that
    /// opened from it.
    private var isCovered: Bool { window?.rootViewController?.presentedViewController != nil }

    // MARK: - Initializers

    init() {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
    }

    required init?(coder: NSCoder) { nil }

    // MARK: - Actions - Hosting

    override func didMoveToWindow() {
        super.didMoveToWindow()
        cancelReveal()
        cancelHide()
        pointer = nil
        hover.view?.removeGestureRecognizer(hover)
        window?.addGestureRecognizer(hover)
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        true
    }

    // MARK: - Actions - Pointer

    @objc private func pointerMoved(_ hover: UIHoverGestureRecognizer) {
        guard let region else { return }
        guard hover.state == .began || hover.state == .changed else {
            pointer = nil
            cancelReveal()
            if region.isRevealed { hideUnlessPointerReturns() }
            return
        }
        pointer = hover.location(in: window)
        cancelHide()
        if region.isRevealed {
            if !isPointer(within: region.sidebarWidth) { hide() }
        } else if isPointer(within: region.revealWidth) {
            revealOncePointerRests(for: region.revealDelay)
        } else {
            cancelReveal()
        }
    }

    /// Whether the pointer is in the window, no farther than `width` from the
    /// sidebar's side of it.
    private func isPointer(within width: CGFloat) -> Bool {
        guard let region, let window, window.isKeyWindow, let pointer, window.bounds.contains(pointer) else {
            return false
        }
        return (region.sidebarOnRight ? window.bounds.maxX - pointer.x : pointer.x - window.bounds.minX) < width
    }

    // MARK: - Actions - Sidebar

    private func revealOncePointerRests(for delay: Duration) {
        guard pendingReveal == nil else { return }
        pendingReveal = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled, let self else { return }
            pendingReveal = nil
            guard !isCovered, let region, isPointer(within: region.revealWidth) else { return }
            region.setRevealed(true)
        }
    }

    private func cancelReveal() {
        pendingReveal?.cancel()
        pendingReveal = nil
    }

    private func hideUnlessPointerReturns() {
        guard pendingHide == nil else { return }
        pendingHide = Task { [weak self] in
            try? await Task.sleep(for: Self.hoverHandoff)
            guard !Task.isCancelled, let self else { return }
            pendingHide = nil
            guard let region, !isPointer(within: region.sidebarWidth) else { return }
            hide()
        }
    }

    private func cancelHide() {
        pendingHide?.cancel()
        pendingHide = nil
    }

    /// Puts the sidebar away, unless something keeps it up.
    private func hide() {
        guard let region, region.dependsOnPointer, !isCovered else { return }
        region.setRevealed(false)
    }
}
