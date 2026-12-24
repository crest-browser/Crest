import SwiftUI
import UIKit

/// Tells of a finger that moves the card out of its list, up or left, from
/// where it plainly goes that way.
///
/// A clear anchor in the card's place hangs the recognizer on the scroll view
/// around the card, above the card's own buttons, which would keep the drag
/// from one inside them. It answers only touches that begin on the card. The
/// scroll views around, the list and the Space pager, wait for it to give a touch
/// up, which it does as soon as the finger goes any other way.
struct BrowserPlatformCardFlickModifier: ViewModifier {
    let isEnabled: Bool
    let direction: BrowserTabCardFlick.Direction
    /// Hears that a new touch has come down on the card.
    let touched: () -> Void
    /// Whether the card may be moved now.
    let mayBegin: () -> Bool
    let changed: (BrowserTabCardFlick.Phase) -> Void

    func body(content: Content) -> some View {
        content.background {
            if isEnabled {
                MobileCardFlickAnchor(direction: direction, touched: touched, mayBegin: mayBegin, changed: changed)
                    .accessibilityHidden(true)
            }
        }
    }
}

private struct MobileCardFlickAnchor: UIViewRepresentable {
    let direction: BrowserTabCardFlick.Direction
    let touched: () -> Void
    let mayBegin: () -> Bool
    let changed: (BrowserTabCardFlick.Phase) -> Void

    func makeUIView(context: Context) -> MobileCardFlickAnchorView {
        let view = MobileCardFlickAnchorView()
        updateUIView(view, context: context)
        return view
    }

    func updateUIView(_ view: MobileCardFlickAnchorView, context: Context) {
        view.direction = direction
        view.touched = touched
        view.mayBegin = mayBegin
        view.changed = changed
    }
}

/// Draws nothing and takes no touches; its frame is the card's at rest.
final class MobileCardFlickAnchorView: UIView {
    // MARK: - Static Variables

    /// How many times further up than sideways a finger goes in a flick up.
    private static let steepness: CGFloat = 2

    // MARK: - Variables

    var direction = BrowserTabCardFlick.Direction.up
    var touched: () -> Void = {}
    var mayBegin: () -> Bool = { false }
    var changed: (BrowserTabCardFlick.Phase) -> Void = { _ in }
    private lazy var recognizer: UIPanGestureRecognizer = {
        let recognizer = UIPanGestureRecognizer(target: self, action: #selector(moved(_:)))
        recognizer.maximumNumberOfTouches = 1
        recognizer.delegate = self
        return recognizer
    }()

    // MARK: - Initializers

    init() {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
    }

    required init?(coder: NSCoder) { nil }

    // MARK: - Actions - Hosting

    override func didMoveToWindow() {
        super.didMoveToWindow()
        recognizer.view?.removeGestureRecognizer(recognizer)
        guard window != nil else { return }
        enclosingScrollViews.first?.addGestureRecognizer(recognizer)
    }

    // MARK: - Actions - Moving

    /// How much of `movement` goes the way the card leaves.
    private func travel(_ movement: CGPoint) -> CGFloat {
        switch direction {
        case .up: -movement.y
        case .left: -movement.x
        }
    }

    /// Whether a finger moving at `velocity` takes the card along. In a pile
    /// every drag that goes left more than up or down does, so none that starts
    /// on a card changes the Space.
    private func takesCard(_ velocity: CGPoint) -> Bool {
        let speed = travel(velocity)
        return switch direction {
        case .up: speed > 0 && speed > Self.steepness * abs(velocity.x)
        case .left: speed > 0 && speed > abs(velocity.y)
        }
    }

    @objc private func moved(_ recognizer: UIPanGestureRecognizer) {
        let distance = travel(recognizer.translation(in: window))
        switch recognizer.state {
        case .began:
            // The card sets out from under the finger, not from where the
            // touch began.
            recognizer.setTranslation(.zero, in: window)
            changed(.moved(0))
        case .changed:
            changed(.moved(distance))
        case .ended:
            changed(.ended(distance: distance, speed: travel(recognizer.velocity(in: window))))
        case .cancelled, .failed:
            changed(.cancelled)
        default:
            break
        }
    }
}

extension MobileCardFlickAnchorView: UIGestureRecognizerDelegate {
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard bounds.contains(touch.location(in: self)) else { return false }
        touched()
        return mayBegin()
    }

    override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard gestureRecognizer === recognizer else { return super.gestureRecognizerShouldBegin(gestureRecognizer) }
        return takesCard(recognizer.velocity(in: window)) && mayBegin()
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        guard let scrollView = otherGestureRecognizer.view as? UIScrollView else { return false }
        return otherGestureRecognizer === scrollView.panGestureRecognizer && isDescendant(of: scrollView)
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        !(otherGestureRecognizer is UIPanGestureRecognizer)
    }
}
