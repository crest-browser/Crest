import AppKit
import SwiftUI

/// Shows what a page asks for its site over the page while it is in full
/// screen in its engine's own window. Only the page's view is in that window,
/// so the card goes on the view itself, and leaves it with full screen.
struct BrowserFullscreenWindowPermission: NSViewRepresentable {
    // MARK: - Variables

    let page: BrowserPage

    // MARK: - Actions - Presentation

    func makeCoordinator() -> NSHostingView<BrowserFullscreenPermission> {
        NSHostingView(rootView: BrowserFullscreenPermission(page: page))
    }

    func makeNSView(context: Context) -> NSView {
        Self.mount(context.coordinator, on: page.nativeView)
        return NSView()
    }

    static func mount(_ overlay: NSView, on container: NSView) {
        overlay.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(overlay)
        NSLayoutConstraint.activate([
            overlay.topAnchor.constraint(equalTo: container.topAnchor, constant: BrowserRootMetrics.noticeInset),
            overlay.trailingAnchor.constraint(
                equalTo: container.trailingAnchor, constant: -BrowserRootMetrics.noticeInset),
        ])
    }

    func updateNSView(_ view: NSView, context: Context) {}

    static func dismantleNSView(_ view: NSView, coordinator card: NSHostingView<BrowserFullscreenPermission>) {
        card.removeFromSuperview()
    }
}
