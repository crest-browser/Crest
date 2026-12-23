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
    /// How many of a bar's rows the piece stands across.
    let lines: Int
    /// The band the piece stands in.
    let band: BrowserLayoutBand
    /// The size the piece lays itself out at, scaled down whole to fit the
    /// cell, as a picture of it carried under the pointer is; nil, the
    /// cell's own size.
    var laidOut: CGSize?
    /// The buttons carried out of or into a field or a group, which it leaves
    /// a gap for. Handed in, so the piece draws again the moment they change.
    var carried: Set<UUID> = []
    /// What the piece draws from, outside the editor's own editing.
    let context: BrowserLayoutPieceContext
    let session: BrowserLayoutEditorSession
    /// The environment SwiftUI gave the canvas.
    let environment: EnvironmentValues

    /// Whether the piece is one button. A group fits each of its own.
    private var isButton: Bool { piece.actions != nil && !piece.isGroup }

    // MARK: - Actions - Presentation

    var body: some View {
        GeometryReader { proxy in
            let size = laidOut ?? proxy.size
            let scale = min(1, proxy.size.width / max(size.width, 1), proxy.size.height / max(size.height, 1))
            BrowserLayoutPieceView(piece: piece, form: form, context: context)
                .frame(width: size.width, height: size.height)
                // The cell is as wide as the piece's columns where it stands.
                .environment(\.browserLayoutGrid, grid(across: size.width))
                .environment(\.browserLayoutSpansRows, form.isAcross && lines > 1)
                .environment(\.browserLayoutBand, band)
                .scaleEffect(scale)
                .modifier(
                    BrowserLayoutEditorButtonFit(
                        size: proxy.size, hides: isButton && piece.hides, scale: fit(in: proxy.size))
                )
        }
        .allowsHitTesting(false)
        .environment(\.browserLayoutIsPicture, true)
        .environment(\.browserLayoutCarried, carried)
        .modifier(
            SpaceForegroundBlend(
                spaces: context.sidebar.availableSpaces, selectedSpaceID: context.model.browser.selectedSpaceID)
        )
        .modifier(
            SpacePagerColorScheme(spaces: context.sidebar.availableSpaces, shown: context.model.browser.shownSpace)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(piece.title))
        .accessibilityValue(piece.hides ? Text(BrowserLayoutActionSettings.title) : Text(""))
        .accessibilityAddTraits(session.selection == piece.id ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { session.selected = .piece(piece.id) }
        .accessibilityActions {
            ForEach(LayoutEdge.all, id: \.tag) { edge in
                Button("Move to \(Text(edge.seen.title))") { session.move(piece, to: edge) }
            }
        }
        .accessibilityAction(named: Text("Move Earlier")) { session.step(piece, backwards: true) }
        .accessibilityAction(named: Text("Move Later")) { session.step(piece, backwards: false) }
        .accessibilityAction(named: Text("Remove")) { session.remove(piece) }
        .environment(\.self, environment)
    }

    // MARK: - Actions - Measuring

    /// How much smaller a button draws in a cell `size` large.
    private func fit(in size: CGSize) -> CGFloat {
        isButton ? BrowserLayoutEditorButtonFit.scale(of: size, hides: piece.hides) : 1
    }

    /// The columns a control's cell `width` wide stands on, measured from
    /// the cell; for any other piece across a row, the row's own, so pins
    /// there take the cells the piece is given; a standard sidebar's
    /// elsewhere.
    private func grid(across width: CGFloat) -> BrowserLayoutGrid {
        guard form.isAcross, let columns = piece.controlColumns else { return line ?? .standard }
        return BrowserLayoutGrid(piece: width, across: columns)
    }
}
