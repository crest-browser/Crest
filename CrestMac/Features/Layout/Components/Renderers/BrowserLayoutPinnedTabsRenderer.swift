import SwiftUI

/// The shown Space's pinned tabs: tiles in a line across a bar or a row, or
/// down a rail, and down a wide side as the sidebar draws them.
struct BrowserLayoutPinnedTabsRenderer: BrowserLayoutComponentRenderer {
    // MARK: - Variables

    let slot: BrowserLayoutComponentSlot

    // MARK: - Actions - Presentation

    var body: some View {
        if slot.form != .column {
            // In a line, each Space in a swipe's view shows its own, and
            // a locked one the room they keep.
            BrowserLayoutPinStrip(
                model: slot.context.model, form: slot.form, holds: Int(slot.piece.units) * slot.lines,
                showsPlaces: slot.context.isInEditor, lines: slot.lines)
        } else {
            BrowserLayoutShownSpacePiece(slot: slot)
        }
    }
}
