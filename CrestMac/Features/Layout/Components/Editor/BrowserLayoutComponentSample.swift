import SwiftUI

/// A component in the editor's tray as it draws across a bar, at the size it
/// starts at, scaled down into the tile's well.
struct BrowserLayoutComponentSample: View {
    // MARK: - Static Variables

    /// The width the component is drawn at before it is scaled into the
    /// well, and how far it is scaled.
    private static let width: CGFloat = 210
    private static let scale: CGFloat = 0.56

    // MARK: - Variables

    let picture: BrowserLayoutComponentPicture

    // MARK: - Actions - Presentation

    var body: some View {
        BrowserLayoutPieceView(piece: picture.sample, form: .bar, context: picture.pieces.lifted)
            .environment(\.browserLayoutIsPicture, true)
            .frame(width: Self.width, height: BrowserLayoutPlan.fieldHeight)
            .scaleEffect(Self.scale)
            .frame(width: Self.width * Self.scale, height: BrowserLayoutPlan.fieldHeight * Self.scale)
    }
}
