import SwiftUI

/// Keeps the AppKit trigger attached to the current menu and its SwiftUI anchor.
struct BrowserNavigationMenuTrigger: NSViewRepresentable {
    // MARK: - Variables

    let anchor: BrowserNavigationMenuAnchor
    let makeMenu: () -> NSMenu?
    let canOpenOnHold: () -> Bool

    // MARK: - Actions - Presentation

    func makeNSView(context: Context) -> BrowserNavigationMenuTriggerView {
        BrowserNavigationMenuTriggerView()
    }

    func updateNSView(_ view: BrowserNavigationMenuTriggerView, context: Context) {
        anchor.view = view
        view.makeMenu = makeMenu
        view.canOpenOnHold = canOpenOnHold
    }
}
