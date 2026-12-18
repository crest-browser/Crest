import SwiftUI

/// The screen with an arrow pointing up into it that Google Meet draws for
/// **Share screen**, in ink on Crest's butter. The row control and the tab menu
/// item wear the same emblem, so the action reads the same wherever it is
/// offered, and neither asks a bare yellow line glyph to carry itself on a
/// light row.
struct BrowserTabShareEmblem: View {
    // MARK: - Static Variables

    /// The name of the action the emblem stands for, wherever it is offered.
    static let title = LocalizedStringResource(
        "Share This Tab", comment: "Makes a running tab share capture this tab instead.")

    /// The badge's diameter at the row control's size.
    static let diameter: CGFloat = 16

    /// The share of the badge the glyph takes.
    private static let glyphScale: CGFloat = 0.62

    // MARK: - Variables

    var diameter: CGFloat = BrowserTabShareEmblem.diameter

    var body: some View {
        Image(systemName: "arrow.up.square")
            .resizable()
            .scaledToFit()
            .fontWeight(.semibold)
            .foregroundStyle(CrestBrandPalette.butter.readableForeground(colorScheme: .light))
            .frame(width: diameter * Self.glyphScale, height: diameter * Self.glyphScale)
            .frame(width: diameter, height: diameter)
            .background { CrestSurfaceLayer(shape: Circle(), tint: CrestBrandPalette.butter) }
            .accessibilityHidden(true)
    }
}
