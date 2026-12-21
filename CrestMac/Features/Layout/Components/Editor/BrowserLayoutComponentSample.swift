import SwiftUI

/// A component in the editor's tray as a piece of it starts across a bar,
/// as the canvas draws one, on the plate the canvas lays under it: at its
/// own size, and scaled down only where it is wider than its tile.
struct BrowserLayoutComponentSample: View {
    // MARK: - Variables

    let picture: BrowserLayoutComponentPicture

    // MARK: - Actions - Presentation

    var body: some View {
        let width = picture.width
        let scale = min(1, picture.room / max(width, 1))
        BrowserLayoutPieceView(piece: picture.sample, form: .bar, context: picture.pieces.lifted)
            .environment(\.browserLayoutIsPicture, true)
            .environment(\.browserLayoutGrid, picture.grid)
            .frame(width: width, height: BrowserLayoutPlan.fieldHeight)
            .scaleEffect(scale)
            .frame(width: width * scale, height: BrowserLayoutPlan.fieldHeight * scale)
    }
}
