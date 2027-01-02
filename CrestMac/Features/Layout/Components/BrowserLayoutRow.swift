import SwiftUI

/// A row of pieces across a bar or a side, each as wide as its units or its
/// control, the ones that grow sharing what is left.
struct BrowserLayoutRow: View {
    // MARK: - Variables

    let row: LayoutRow
    let form: BrowserLayoutPieceForm
    let context: BrowserLayoutPieceContext

    /// The pieces the row folded away, which its overflow button offers.
    @State private var overflow = BrowserLayoutRowFit.Overflow()
    @Environment(\.browserLayoutGrid) private var grid
    @Environment(\.browserLayoutBand) private var band
    @Environment(\.browserLayoutHiddenButtons) private var hiddenButtons
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: - Actions - Presentation

    var body: some View {
        let pieces = BrowserLayoutPlan.pieces(in: .layoutRow(row))
        let growsAcross = pieces.contains { $0.grows || $0.kind.role.isEmptyRoom }
        let makesRoomForPins =
            context.model.sidebarInteraction.carriesTab && pieces.contains(where: \.kind.role.standsAsPins)
        BrowserLayoutRowFit(
            row: row, spacing: grid.gap, folds: !context.isInEditor, keptInView: context.plan.keptInView,
            core: context.model.browser.core, hiddenButtons: hiddenButtons?.hiddenCells(in: pieces) ?? [],
            onOverflow: { next in
                if overflow != next { overflow = next }
            }
        ) {
            ForEach(pieces) { piece in
                BrowserLayoutPieceView(piece: piece, form: form, context: context)
                    .accessibilityHidden(overflow.folded.contains(piece.id))
                    // The row reads it only from each piece's outermost
                    // modifiers.
                    .layoutValue(key: BrowserLayoutRowFit.PieceID.self, value: piece.id)
            }
            BrowserLayoutRowOverflow(folded: overflow.pieces, context: context)
                .layoutValue(key: BrowserLayoutRowFit.IsOverflow.self, value: true)
        }
        .frame(maxHeight: .infinity)
        // A row nothing in it grows across leaves the room past its pieces
        // free to move the window.
        .background {
            if !growsAcross {
                BrowserLayoutChromeSurface(isInEditor: context.isInEditor)
                    .accessibilityHidden(true)
            }
        }
        // Pins make room as a tab is picked up and give it back as it is
        // let go, the row's other pieces moving with them.
        .animation(CrestMotion.dragSource.unlessReducingMotion(reduceMotion), value: makesRoomForPins)
        // Buttons one over another stand taller than the row's fields, and
        // every button takes presses over the row's whole band, and as far past
        // its ends as between two pieces, where a local page's menu beside
        // Reload draws. The editor folds nothing, and its pieces' badges reach
        // past the row.
        .clipShape(
            BrowserLayoutRowBounds(depth: band.depth, reach: grid.gap / 2, outset: context.isInEditor ? 60 : 0))
    }
}

/// What a row shows of its pieces: all of its band across it, `depth` deep,
/// and nothing past `reach` from its ends, where the pieces it folds away
/// stand.
private struct BrowserLayoutRowBounds: Shape {
    // MARK: - Variables

    let depth: CGFloat
    /// How far past its ends its buttons reach.
    let reach: CGFloat
    /// How far past its ends and its band it shows them all the same.
    let outset: CGFloat

    // MARK: - Actions - Drawing

    nonisolated func path(in rect: CGRect) -> Path {
        Path(rect.insetBy(dx: -reach - outset, dy: min(0, (rect.height - depth) / 2) - outset))
    }
}
