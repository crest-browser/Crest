import SwiftUI

/// A row of pieces across a bar or a side, each as wide as its units or its
/// control, the ones that grow sharing what is left.
struct BrowserLayoutRow: View {
    // MARK: - Variables

    let row: LayoutRow
    let form: BrowserLayoutPieceForm
    let context: BrowserLayoutPieceContext

    /// The pieces the row folded away, which its overflow button offers.
    @State private var folded: Set<UUID> = []
    @Environment(\.browserLayoutGrid) private var grid
    @Environment(\.browserLayoutHiddenButtons) private var hiddenButtons
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let space = "browser-layout-row"

    // MARK: - Actions - Presentation

    var body: some View {
        let pieces = BrowserLayoutPlan.pieces(in: .layoutRow(row))
        BrowserLayoutRowFit(
            row: row, spacing: grid.gap, folds: !context.isInEditor, keptInView: context.plan.keptInView,
            core: context.model.browser.core
        ) {
            ForEach(pieces) { piece in
                BrowserLayoutPieceView(piece: piece, form: form, context: context)
                    .accessibilityHidden(folded.contains(piece.id))
                    .onGeometryChange(for: Bool.self) { proxy in
                        // Past either end, as a right-to-left row folds them
                        // to its other side.
                        abs(proxy.frame(in: .named(Self.space)).minX) > BrowserLayoutRowFit.foldedOffset / 2
                    } action: { isFolded in
                        if isFolded { folded.insert(piece.id) } else { folded.remove(piece.id) }
                    }
                    // The row reads it only from each piece's outermost
                    // modifiers.
                    .layoutValue(key: BrowserLayoutRowFit.PieceID.self, value: piece.id)
            }
            BrowserLayoutRowOverflow(folded: pieces.filter(isFolded), context: context)
                .layoutValue(key: BrowserLayoutRowFit.IsOverflow.self, value: true)
        }
        .coordinateSpace(.named(Self.space))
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
        // The editor folds nothing, and its pieces' badges reach past the row.
        .clipShape(Rectangle().inset(by: context.isInEditor ? -60 : 0))
    }

    /// Whether the row folded `piece` away, rather than left it out for now.
    private func isFolded(_ piece: LayoutPiece) -> Bool {
        folded.contains(piece.id) && !(piece.hides && hiddenButtons?.ids.contains(piece.id) == true)
    }

    private var growsAcross: Bool {
        BrowserLayoutPlan.pieces(in: .layoutRow(row)).contains { $0.grows || $0.kind.role.isEmptyRoom }
    }

    /// Whether the row's pins make room for a carried tab.
    private var makesRoomForPins: Bool {
        context.model.sidebarInteraction.carriesTab
            && BrowserLayoutPlan.pieces(in: .layoutRow(row)).contains(where: \.kind.role.standsAsPins)
    }
}
