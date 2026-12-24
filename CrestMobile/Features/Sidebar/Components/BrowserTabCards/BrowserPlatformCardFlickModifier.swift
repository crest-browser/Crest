import SwiftUI
import UIKit

/// Tells of a finger that moves the card up, from where it plainly goes up
/// rather than sideways.
///
/// A clear anchor in the card's place hangs the recognizer on the scroll view
/// around the card, above the card's own buttons, which would keep the drag
/// from one inside them. It answers only touches that begin on the card. The
/// scroll views around wait for it to give a touch up, which it does as soon
/// as the finger goes any other way.
struct BrowserPlatformCardFlickModifier: ViewModifier {
    let isEnabled: Bool
    /// Whether the card may be moved now.
    let mayBegin: () -> Bool
    let changed: (BrowserTabCardFlick.Phase) -> Void

    func body(content: Content) -> some View {
        content.background {
            if isEnabled {
                MobileCardFlickAnchor(mayBegin: mayBegin, changed: changed)
                    .accessibilityHidden(true)
            }
        }
    }
}

private struct MobileCardFlickAnchor: UIViewRepresentable {
    let mayBegin: () -> Bool
    let changed: (BrowserTabCardFlick.Phase) -> Void

    func makeUIView(context: Context) -> MobileCardFlickAnchorView {
        let view = MobileCardFlickAnchorView()
        updateUIView(view, context: context)
        return view
    }

    func updateUIView(_ view: MobileCardFlickAnchorView, context: Context) {
        view.mayBegin = mayBegin
        view.changed = changed
    }
}

/// Draws nothing and takes no touches; its frame is the card's at rest.
final class MobileCardFlickAnchorView: UIView {
    // MARK: - Static Variables

    /// How many times further up than sideways a finger goes in a flick.
    private static let steepness: CGFloat = 2
    /// How near its end a list counts as scrolled there.
    private static let tolerance: CGFloat = 1

    // MARK: - Variables

    var mayBegin: () -> Bool = { false }
    var changed: (BrowserTabCardFlick.Phase) -> Void = { _ in }
    private lazy var recognizer: UIPanGestureRecognizer = {
        let recognizer = UIPanGestureRecognizer(target: self, action: #selector(moved(_:)))
        recognizer.maximumNumberOfTouches = 1
        recognizer.delegate = self
        return recognizer
    }()

    /// Whether the list around the line of cards has more to show further down,
    /// which a finger that goes up then brings into view.
    private var listScrollsOn: Bool {
        guard let list = enclosingScrollViews.dropFirst().first else { return false }
        let last = list.contentSize.height + list.adjustedContentInset.bottom - list.bounds.height
        return last - list.contentOffset.y > Self.tolerance
    }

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

    @objc private func moved(_ recognizer: UIPanGestureRecognizer) {
        let distance = -recognizer.translation(in: window).y
        switch recognizer.state {
        case .began:
            // The card sets out from under the finger, not from where the
            // touch began.
            recognizer.setTranslation(.zero, in: window)
            changed(.moved(0))
        case .changed:
            changed(.moved(distance))
        case .ended:
            changed(.ended(distance: distance, speed: -recognizer.velocity(in: window).y))
        case .cancelled, .failed:
            changed(.cancelled)
        default:
            break
        }
    }
}

extension MobileCardFlickAnchorView: UIGestureRecognizerDelegate {
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        bounds.contains(touch.location(in: self)) && mayBegin() && !listScrollsOn
    }

    override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard gestureRecognizer === recognizer else { return super.gestureRecognizerShouldBegin(gestureRecognizer) }
        let velocity = recognizer.velocity(in: window)
        return velocity.y < 0 && -velocity.y > Self.steepness * abs(velocity.x) && mayBegin()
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
