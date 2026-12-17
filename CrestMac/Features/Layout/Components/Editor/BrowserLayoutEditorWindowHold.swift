import AppKit
import SwiftUI

/// Holds the window still while the layout editor shows, so a press anywhere
/// on the chrome being edited, under the title bar included, picks up a piece
/// rather than moving the window (`BrowserWindowTitleBarGuard`).
struct BrowserLayoutEditorWindowHold: NSViewRepresentable {
    func makeNSView(context: Context) -> BrowserLayoutEditorWindowHoldView {
        BrowserLayoutEditorWindowHoldView()
    }

    func updateNSView(_ nsView: BrowserLayoutEditorWindowHoldView, context: Context) {}
}

/// The view behind `BrowserLayoutEditorWindowHold`: it claims its window's
/// title-bar guard while it is in the window, and takes no presses.
@MainActor
final class BrowserLayoutEditorWindowHoldView: NSView {
    // MARK: - Variables

    private weak var heldWindow: NSWindow?

    // MARK: - Actions - Hit Testing

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    // MARK: - Actions - Holding

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        if newWindow !== heldWindow, let heldWindow {
            BrowserWindowTitleBarGuard.guarding(heldWindow).release(by: self)
            self.heldWindow = nil
        }
        super.viewWillMove(toWindow: newWindow)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let window, heldWindow !== window else { return }
        heldWindow = window
        BrowserWindowTitleBarGuard.guarding(window).claim(by: self)
    }
}
