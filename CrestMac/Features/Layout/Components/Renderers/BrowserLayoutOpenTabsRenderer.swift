import SwiftUI

/// The shown Space's open tabs, folders and Split Views: a strip of chips
/// across a bar or a row, and down a wide side as the sidebar draws them.
/// While the Space is locked, the room they keep.
struct BrowserLayoutOpenTabsRenderer: BrowserLayoutComponentRenderer {
    // MARK: - Variables

    let slot: BrowserLayoutComponentSlot

    // MARK: - Actions - Presentation

    var body: some View {
        if slot.form == .column || slot.context.isShownSpaceLocked {
            BrowserLayoutShownSpacePiece(slot: slot)
        } else {
            BrowserLayoutTabStrip(model: slot.context.model, form: slot.form, pages: !slot.context.isInEditor)
        }
    }
}
