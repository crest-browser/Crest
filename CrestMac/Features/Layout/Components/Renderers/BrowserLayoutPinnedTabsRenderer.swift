import SwiftUI

/// The shown Space's pinned tabs: tiles in a line across a bar or a row, or
/// down a rail, and down a wide side as the sidebar draws them.
struct BrowserLayoutPinnedTabsRenderer: BrowserLayoutComponentRenderer {
    // MARK: - Static Variables

    static let traySection: BrowserLayoutTraySection? = .tabs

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

    // MARK: - Actions - Outside a Piece

    /// How the pins fill their rows down a wide side: how many a row holds,
    /// and whether a short last row stretches across. Fewer to a row, the
    /// piece takes the rows its pins need.
    @ViewBuilder static func settings(_ editing: BrowserLayoutPieceSettings) -> some View {
        if editing.form == .column {
            BrowserLayoutPinRowsSettings(editing: editing)
        }
    }

    /// The shown Space's pins, each showing its page.
    static func foldedItem(_ folded: BrowserLayoutFoldedPiece) -> BrowserLayoutPinsMenu {
        BrowserLayoutPinsMenu(folded: folded)
    }

    /// Tiles across the side.
    static func columnMark() -> some View {
        HStack(spacing: 1.5) {
            ForEach(0..<3, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 1).fill(.tertiary).frame(height: 4)
            }
        }
    }
}
