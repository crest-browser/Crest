import SwiftUI

/// What shows while a grabber is held in the layout editor: the columns of
/// the piece's side as faint bands of Crest blue, and the sizes its run
/// snaps to as hairlines across it. The canvas lays it over the room the
/// piece's row or column spans.
struct BrowserLayoutEditorGuides: View {
    // MARK: - Static Variables

    private static let bandRadius: CGFloat = 4
    private static let bandOpacity: Double = 0.09
    private static let stopOpacity: Double = 0.4

    // MARK: - Variables

    /// The side's columns and the run's stops, in its own coordinates.
    let bands: [CGRect]
    let stops: [CGRect]

    // MARK: - Actions - Presentation

    var body: some View {
        Canvas { context, _ in
            let band = GraphicsContext.Shading.color(CrestBrandPalette.crestBlue.opacity(Self.bandOpacity))
            for rect in bands {
                context.fill(Path(roundedRect: rect, cornerRadius: Self.bandRadius), with: band)
            }
            let stop = GraphicsContext.Shading.color(CrestBrandPalette.crestBlue.opacity(Self.stopOpacity))
            for rect in stops {
                context.fill(Path(rect), with: stop)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
