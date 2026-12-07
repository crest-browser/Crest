import AppKit
import SwiftUI

/// Scrolls the Space manager's board sideways for every sideways scroll over
/// it: a trackpad's swipe and its momentum, a mouse's sideways wheel, or its
/// wheel with Shift held. The board's own scroll view never sees most of
/// them: a card's list takes a sideways scroll without passing it on, and
/// the ground between the cards moves the window. An up or down scroll stays
/// with the card's list under the pointer.
struct BrowserSpaceBoardWheel: NSViewRepresentable {
    // MARK: - Variables

    /// Whether sideways scrolls move the board now.
    let isEnabled: Bool
    /// Moves the board by a distance in points, toward its end when positive.
    let scroll: @MainActor (CGFloat) -> Void

    func makeNSView(context: Context) -> WheelView { WheelView() }

    func updateNSView(_ view: WheelView, context: Context) {
        view.isEnabled = isEnabled
        view.scroll = scroll
    }

    static func dismantleNSView(_ view: WheelView, coordinator: ()) { view.stop() }

    // MARK: - Types

    final class WheelView: NSView {
        /// How far one line of a mouse wheel moves the board.
        private static let lineDistance: CGFloat = 16

        var isEnabled = true
        var scroll: @MainActor (CGFloat) -> Void = { _ in }
        private var monitor: Any?

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            stop()
            guard window != nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
                self?.handle(event) ?? event
            }
        }

        func stop() {
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
        }

        /// Takes a sideways scroll over the board, and lets every other one
        /// go on.
        private func handle(_ event: NSEvent) -> NSEvent? {
            guard isEnabled, let window, event.window === window, !isHiddenOrHasHiddenAncestor,
                bounds.contains(convert(event.locationInWindow, from: nil)),
                abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY)
            else { return event }
            let distance =
                event.hasPreciseScrollingDeltas ? event.scrollingDeltaX : event.scrollingDeltaX * Self.lineDistance
            scroll(-distance)
            return nil
        }
    }
}
