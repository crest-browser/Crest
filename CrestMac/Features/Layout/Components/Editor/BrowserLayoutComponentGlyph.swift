import SwiftUI

/// A button component in the editor's tray: its symbol at the size a bar
/// draws it.
struct BrowserLayoutComponentGlyph: View {
    // MARK: - Static Variables

    /// The symbol's size, and the plate it stands on.
    private static let symbolSize: CGFloat = 14
    private static let plate: CGFloat = 28

    // MARK: - Variables

    let kind: LayoutPieceKind

    // MARK: - Actions - Presentation

    var body: some View {
        Image(systemName: kind.symbol)
            .font(.system(size: Self.symbolSize, weight: .medium))
            .frame(width: Self.plate, height: Self.plate)
    }
}
