import AppKit
import SwiftUI

/// Holds the window still while the layout editor shows, so a press anywhere
/// on the chrome being edited, under the title bar included, picks up a piece
/// rather than moving the window (`BrowserWindowTitleBarGuard`). The window's
/// own buttons fade out and take no presses meanwhile, since the editor draws
/// them as a piece that moves with the layout.
struct BrowserLayoutEditorWindowHold: NSViewRepresentable {
    func makeNSView(context: Context) -> BrowserLayoutEditorWindowHoldView {
        BrowserLayoutEditorWindowHoldView()
    }

    func updateNSView(_ nsView: BrowserLayoutEditorWindowHoldView, context: Context) {}
}

/// The view behind `BrowserLayoutEditorWindowHold`: it claims its window's
/// title-bar guard and stills its buttons while it is in the window, and takes
/// no presses.
@MainActor
final class BrowserLayoutEditorWindowHoldView: NSView {
    // MARK: - Variables

    private static let buttons: [NSWindow.ButtonType] = [.closeButton, .miniaturizeButton, .zoomButton]

    private weak var heldWindow: NSWindow?

    // MARK: - Actions - Hit Testing

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    // MARK: - Actions - Holding

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        if newWindow !== heldWindow, let heldWindow {
            BrowserWindowTitleBarGuard.guarding(heldWindow).release(by: self)
            Self.still(heldWindow, isStill: false)
            self.heldWindow = nil
        }
        super.viewWillMove(toWindow: newWindow)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let window, heldWindow !== window else { return }
        heldWindow = window
        BrowserWindowTitleBarGuard.guarding(window).claim(by: self)
        Self.still(window, isStill: true)
    }

    private static func still(_ window: NSWindow, isStill: Bool) {
        for type in buttons {
            guard let button = window.standardWindowButton(type) else { continue }
            button.alphaValue = isStill ? 0 : 1
            button.isEnabled = !isStill
        }
    }
}
