import SwiftUI

/// The shown Space as a field that grows into a list of every Space to pick
/// from.
struct BrowserLayoutSpaceSelectorRenderer: BrowserLayoutComponentRenderer {
    // MARK: - Static Variables

    static let traySection: BrowserLayoutTraySection? = .spaces

    // MARK: - Variables

    let slot: BrowserLayoutComponentSlot

    // MARK: - Actions - Presentation

    var body: some View {
        let context = slot.context
        BrowserLayoutSpaceSelector(
            browser: context.model.browser, form: slot.form, presentation: context.spaceSelector,
            selectSpace: context.sidebar.selectSpace, isInEditor: context.isInEditor)
    }

    // MARK: - Actions - Outside a Piece

    /// Every Space, switching to the one chosen.
    static func foldedItem(_ folded: BrowserLayoutFoldedPiece) -> BrowserLayoutSpacesMenu {
        BrowserLayoutSpacesMenu(folded: folded)
    }
}
