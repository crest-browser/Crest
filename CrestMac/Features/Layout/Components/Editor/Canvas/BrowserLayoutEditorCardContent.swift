import SwiftUI

/// The card widgets standing together down a side share in the layout
/// editor's canvas, as large as their cells.
struct BrowserLayoutEditorCardContent: View {
    // MARK: - Variables

    let context: BrowserLayoutPieceContext
    /// The environment SwiftUI gave the canvas.
    let environment: EnvironmentValues

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: BrowserLayoutPlan.plateRadius, style: .continuous)
    }

    // MARK: - Actions - Presentation

    var body: some View {
        CrestSurfaceLayer(shape: shape)
            .overlay { shape.strokeBorder(CrestBrandTheme.line, lineWidth: CrestLayout.hairline) }
            .modifier(
                SpacePagerColorScheme(spaces: context.sidebar.availableSpaces, shown: context.model.browser.shownSpace)
            )
            .accessibilityHidden(true)
            .environment(\.self, environment)
    }
}
