import SwiftUI

/// A command's button in the editor's tray, as the canvas draws one across
/// a bar, at its own size.
struct BrowserLayoutComponentSample: View {
    // MARK: - Variables

    let picture: BrowserLayoutComponentPicture

    // MARK: - Actions - Presentation

    var body: some View {
        BrowserLayoutPieceView(piece: picture.sample, form: .bar, context: picture.pieces.lifted)
            .environment(\.browserLayoutIsPicture, true)
            .environment(\.browserLayoutGrid, picture.grid)
            .frame(width: picture.width, height: BrowserLayoutPlan.fieldHeight)
    }
}
