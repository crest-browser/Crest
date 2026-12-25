import SwiftUI
import UIKit

/// A finger that carries something: from where it came down, wherever it goes,
/// until it lets go. The scroll view it may lie in waits for it, and a tap
/// stays a tap. Points are the window's, as the system reports them.
struct MobileLayoutCarry: UIGestureRecognizerRepresentable {
    // MARK: - Types

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        // MARK: - Actions - Recognizing

        func gestureRecognizer(
            _ recognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer
        ) -> Bool {
            other is UIPanGestureRecognizer
        }
    }

    // MARK: - Variables

    /// The finger moved far enough to carry what lies where it came down.
    let lift: (CGPoint) -> Void
    let move: (CGPoint) -> Void
    let drop: () -> Void
    /// The system took the finger away.
    let cancel: () -> Void

    // MARK: - Actions - Recognizing

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator()
    }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let recognizer = UIPanGestureRecognizer()
        recognizer.maximumNumberOfTouches = 1
        recognizer.delegate = context.coordinator
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        let point = context.converter.location(in: .global)
        switch recognizer.state {
        case .began:
            let moved = recognizer.translation(in: recognizer.view)
            lift(CGPoint(x: point.x - moved.x, y: point.y - moved.y))
            move(point)
        case .changed: move(point)
        case .ended: drop()
        case .cancelled, .failed: cancel()
        default: break
        }
    }
}
