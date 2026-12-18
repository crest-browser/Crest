import AppKit
import SwiftUI

/// The pointer over one of the layout editor's handles, taken in AppKit, as
/// the canvas takes it over a piece: the hover, a press that moves into a
/// drag, and a click, which gets the view to hang a menu from. The handle
/// draws itself in SwiftUI underneath.
struct BrowserLayoutEditorPointerInput: NSViewRepresentable {
    // MARK: - Types

    final class Input: NSView {
        // MARK: - Variables

        var input: BrowserLayoutEditorPointerInput?
        /// Where the press began, in the window, while the button is down.
        private var press: CGPoint?
        /// Whether the press has moved far enough to be a drag.
        private var isDragging = false
        private lazy var tracking = NSTrackingArea(
            rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self)

        // MARK: - Initializers

        override init(frame: NSRect) {
            super.init(frame: frame)
            addTrackingArea(tracking)
            setAccessibilityElement(false)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        // MARK: - Actions - Input

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func resetCursorRects() {
            if let cursor = input?.cursor { addCursorRect(bounds, cursor: cursor) }
        }

        override func mouseEntered(with event: NSEvent) {
            input?.hover(true)
        }

        override func mouseExited(with event: NSEvent) {
            input?.hover(false)
        }

        override func mouseDown(with event: NSEvent) {
            press = event.locationInWindow
            isDragging = false
        }

        override func mouseDragged(with event: NSEvent) {
            guard let press, let input, let drag = input.drag else { return }
            let translation = Self.translation(from: press, to: event.locationInWindow)
            if !isDragging, hypot(translation.width, translation.height) < input.dragDistance { return }
            isDragging = true
            drag(translation)
        }

        override func mouseUp(with event: NSEvent) {
            defer {
                press = nil
                isDragging = false
            }
            guard let press, let input else { return }
            if isDragging {
                input.dragEnd(Self.translation(from: press, to: event.locationInWindow))
            } else {
                input.click(self)
            }
        }

        /// How far the pointer has moved from `start` to `end`, across and
        /// down, as SwiftUI measures a drag.
        private static func translation(from start: CGPoint, to end: CGPoint) -> CGSize {
            CGSize(width: end.x - start.x, height: start.y - end.y)
        }
    }

    // MARK: - Variables

    /// The cursor over the handle, or nil for the arrow.
    var cursor: NSCursor?
    /// How far a press moves before it is a drag.
    var dragDistance: CGFloat = 2
    var hover: (Bool) -> Void = { _ in }
    /// Takes how far a drag has moved, or nil for a handle that only clicks.
    var drag: ((CGSize) -> Void)?
    var dragEnd: (CGSize) -> Void = { _ in }
    /// Takes the view a click landed on, to hang a menu from.
    var click: (NSView) -> Void = { _ in }

    // MARK: - Actions - Hosting

    func makeNSView(context: Context) -> Input {
        Input()
    }

    func updateNSView(_ view: Input, context: Context) {
        let cursorChanged = view.input?.cursor !== cursor
        view.input = self
        if cursorChanged { view.window?.invalidateCursorRects(for: view) }
    }
}
