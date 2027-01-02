import SwiftUI

// MARK: - Types

/// The trigger a navigation control's accessibility action opens its menu from.
@MainActor
final class BrowserNavigationMenuAnchor {
    weak var view: BrowserNavigationMenuTriggerView?
}

/// Gives a navigation button the same menu for a secondary click, a held
/// press and the accessibility Show Menu action.
struct BrowserNavigationMenuModifier: ViewModifier {
    // MARK: - Variables

    var isEnabled = true
    var pressReach = EdgeInsets()
    var canOpenOnHold: () -> Bool = { true }
    let makeMenu: () -> NSMenu

    @State private var anchor = BrowserNavigationMenuAnchor()

    // MARK: - Actions - Presentation

    func body(content: Content) -> some View {
        content
            .overlay {
                if isEnabled {
                    BrowserNavigationMenuTrigger(anchor: anchor, makeMenu: makeMenu, canOpenOnHold: canOpenOnHold)
                        .padding(pressReach.givenBack)
                        .accessibilityHidden(true)
                }
            }
            .accessibilityAction(.showMenu) { anchor.view?.presentMenuBelowControl() }
    }
}
