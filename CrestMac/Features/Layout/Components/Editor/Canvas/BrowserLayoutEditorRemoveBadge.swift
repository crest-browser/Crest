import SwiftUI

/// The badge on the piece the pointer rests on in the layout editor, which
/// takes the piece out of the layout. The canvas takes the press on it.
struct BrowserLayoutEditorRemoveBadge: View {
    // MARK: - Static Variables

    static let size: CGFloat = 18

    // MARK: - Variables

    let context: BrowserLayoutPieceContext
    /// The environment SwiftUI gave the canvas.
    let environment: EnvironmentValues

    // MARK: - Actions - Presentation

    var body: some View {
        Image(systemName: "minus")
            .font(.system(size: 9, weight: .bold))
            .foregroundStyle(.primary)
            .frame(width: Self.size, height: Self.size)
            .background {
                CrestSurfaceLayer(shape: Circle())
                    .overlay { Circle().strokeBorder(CrestColor.subtleBorder, lineWidth: 0.5) }
            }
            .modifier(
                SpacePagerColorScheme(spaces: context.sidebar.availableSpaces, shown: context.model.browser.shownSpace)
            )
            .accessibilityHidden(true)
            .environment(\.self, environment)
    }
}
