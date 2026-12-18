import SwiftUI
import UIKit

struct MobileSidebarPointerReveal: ViewModifier {
    // MARK: - Variables

    let navigation: MobileBrowserNavigationState
    let sidebarWidth: CGFloat
    let isAllowed: Bool

    @Environment(\.scenePhase) private var scenePhase

    private var appearance: BrowserDeviceAppearanceStore { .shared }
    private var sidebarOnRight: Bool { appearance.sidebarOnRight }
    private var tracksPointer: Bool {
        UIDevice.current.userInterfaceIdiom == .pad && scenePhase == .active
            && isAllowed && navigation.regularSidebarPresentation == .collapsed
    }
    private var revealWidth: CGFloat {
        CGFloat(pointerSetting(appearance.sidebarRevealWidth, within: .sidebarRevealWidth))
    }
    private var revealDelay: Duration {
        .milliseconds(pointerSetting(appearance.sidebarRevealDelay, within: .sidebarRevealDelay))
    }

    // MARK: - Actions - Presentation

    func body(content: Content) -> some View {
        content.background {
            if tracksPointer {
                MobileSidebarPointerRegion(
                    sidebarOnRight: sidebarOnRight,
                    revealWidth: revealWidth,
                    retentionWidth: BrowserSidebarPresentation.floatingHoverRegionWidth(sidebarWidth: sidebarWidth)
                        + BrowserSidebarPresentation.floating.exitMargin,
                    revealDelay: revealDelay,
                    isRevealed: navigation.isRegularSidebarRevealedByPointer,
                    revealChanged: navigation.setRegularSidebarPointerRevealed
                )
                .accessibilityHidden(true)
                .id(sidebarOnRight)
            }
        }
        .onChange(of: tracksPointer) { _, tracksPointer in
            if !tracksPointer { navigation.setRegularSidebarPointerRevealed(false) }
        }
        .onChange(of: sidebarOnRight) {
            navigation.setRegularSidebarPointerRevealed(false)
        }
    }

    private func pointerSetting(_ value: Double, within setting: AppearanceNumber) -> Double {
        guard value.isFinite else { return setting.standard }
        let clamped = min(max(value, setting.minimum), setting.maximum)
        guard let step = setting.step else { return clamped }
        return (clamped / step).rounded() * step
    }
}

/// Observes the pointer from the window so the edge and floating card share
/// one hover stream. The anchor never takes hits from the page or sidebar.
private struct MobileSidebarPointerRegion: UIViewRepresentable {
    // MARK: - Variables

    let sidebarOnRight: Bool
    let revealWidth: CGFloat
    let retentionWidth: CGFloat
    let revealDelay: Duration
    let isRevealed: Bool
    let revealChanged: @MainActor (Bool) -> Void

    // MARK: - Actions - Lifecycle

    func makeUIView(context: Context) -> AnchorView {
        let view = AnchorView()
        view.isUserInteractionEnabled = false
        view.region = self
        return view
    }

    func updateUIView(_ view: AnchorView, context: Context) {
        view.region = self
    }

    final class AnchorView: UIView, UIGestureRecognizerDelegate {
        // MARK: - Static Variables

        /// UIKit can end and restart hover recognition as the pointer moves
        /// between surfaces. Allow that handoff before treating it as an exit.
        private static let hoverExitGrace: Duration = .milliseconds(150)

        // MARK: - Variables

        var region: MobileSidebarPointerRegion?
        private var pendingReveal: Task<Void, Never>?
        private var pendingDismissal: Task<Void, Never>?
        private lazy var hover: UIHoverGestureRecognizer = {
            let gesture = UIHoverGestureRecognizer(target: self, action: #selector(pointerMoved(_:)))
            gesture.allowedTouchTypes = [NSNumber(value: UITouch.TouchType.indirectPointer.rawValue)]
            gesture.cancelsTouchesInView = false
            gesture.delaysTouchesBegan = false
            gesture.delaysTouchesEnded = false
            gesture.delegate = self
            return gesture
        }()

        // MARK: - Actions - Window

        override func didMoveToWindow() {
            super.didMoveToWindow()
            cancelPendingReveal()
            cancelPendingDismissal()
            hover.view?.removeGestureRecognizer(hover)
            window?.addGestureRecognizer(hover)
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            true
        }

        // MARK: - Actions - Reveal

        @objc private func pointerMoved(_ gesture: UIHoverGestureRecognizer) {
            guard let region, let window else { return }
            guard gesture.state == .began || gesture.state == .changed else {
                cancelPendingReveal()
                if region.isRevealed { dismissAfterHoverEnds() }
                return
            }
            cancelPendingDismissal()
            let point = gesture.location(in: window)
            let bounds = window.bounds
            let distance = region.sidebarOnRight ? bounds.maxX - point.x : point.x - bounds.minX
            let width = region.isRevealed ? region.retentionWidth : region.revealWidth
            guard window.isKeyWindow, bounds.contains(point), distance < width else {
                cancelPendingReveal()
                if region.isRevealed { region.revealChanged(false) }
                return
            }
            guard !region.isRevealed, pendingReveal == nil else { return }
            pendingReveal = Task { [weak self] in
                try? await Task.sleep(for: region.revealDelay)
                guard !Task.isCancelled, let self else { return }
                self.pendingReveal = nil
                guard self.window?.isKeyWindow == true else { return }
                self.region?.revealChanged(true)
            }
        }

        private func cancelPendingReveal() {
            pendingReveal?.cancel()
            pendingReveal = nil
        }

        private func dismissAfterHoverEnds() {
            guard pendingDismissal == nil else { return }
            pendingDismissal = Task { [weak self] in
                try? await Task.sleep(for: Self.hoverExitGrace)
                guard !Task.isCancelled, let self else { return }
                self.pendingDismissal = nil
                self.region?.revealChanged(false)
            }
        }

        private func cancelPendingDismissal() {
            pendingDismissal?.cancel()
            pendingDismissal = nil
        }
    }
}
