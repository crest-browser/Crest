import SwiftUI

/// What a cell of the layout editor's canvas draws for one piece: the piece
/// as it stands where it is placed, on the Space's colors, standing for its
/// control rather than acting. The cell draws the plate under it, and the
/// canvas takes every press over it, so the piece answers the pointer as
/// one.
struct BrowserLayoutEditorPieceContent: View {
    // MARK: - Variables

    let piece: LayoutPiece
    let form: BrowserLayoutPieceForm
    /// The columns of the row the piece stands across, nil anywhere else.
    let line: BrowserLayoutGrid?
    /// What the piece draws from, outside the editor's own editing.
    let context: BrowserLayoutPieceContext
    let session: BrowserLayoutEditorSession
    /// The environment SwiftUI gave the canvas.
    let environment: EnvironmentValues

    // MARK: - Actions - Presentation

    var body: some View {
        GeometryReader { proxy in
            BrowserLayoutPieceView(piece: piece, form: form, context: context)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                // The cell is as wide as the piece's columns where it stands.
                .environment(\.browserLayoutGrid, grid(across: proxy.size.width))
                // A cell taller than a row's field stands across both rows
                // of its bar.
                .environment(
                    \.browserLayoutSpansRows,
                    form.isAcross && proxy.size.height > BrowserLayoutPlan.fieldHeight + CrestLayout.hairline)
        }
        .allowsHitTesting(false)
        .environment(\.browserLayoutIsPicture, true)
        .environment(\.browserLayoutCarriedPiece, session.drag?.piece.id)
        .modifier(
            SpaceForegroundBlend(
                spaces: context.sidebar.availableSpaces, selectedSpaceID: context.model.browser.selectedSpaceID)
        )
        .modifier(
            SpacePagerColorScheme(spaces: context.sidebar.availableSpaces, shown: context.model.browser.shownSpace)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(piece.kind.title))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(named: Text("Move Earlier")) { session.step(piece, backwards: true) }
        .accessibilityAction(named: Text("Move Later")) { session.step(piece, backwards: false) }
        .accessibilityAction(named: Text("Remove")) { session.remove(piece) }
        .environment(\.self, environment)
    }

    /// The columns a control's cell `width` wide stands on, measured from
    /// the cell; for any other piece across a row, the row's own, so pins
    /// there take the cells the piece is given; a standard sidebar's
    /// elsewhere.
    private func grid(across width: CGFloat) -> BrowserLayoutGrid {
        let gap = BrowserLayoutGrid.spacedGap
        guard form.isAcross, let units = piece.kind.controlUnits, units > 0 else { return line ?? .standard }
        return BrowserLayoutGrid(column: (width - CGFloat(units - 1) * gap) / CGFloat(units), gap: gap)
    }
}
