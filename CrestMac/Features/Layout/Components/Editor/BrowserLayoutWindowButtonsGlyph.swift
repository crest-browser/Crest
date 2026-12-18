import SwiftUI

/// The window's buttons as the layout editor draws them: three lights where
/// the window's own stand, which hide while it edits.
struct BrowserLayoutWindowButtonsGlyph: View {
    // MARK: - Static Variables

    /// The size of each of AppKit's buttons, and the room between them, so
    /// the lights stand where the window's own do from their columns'
    /// start.
    private static let diameter: CGFloat = 14
    private static let spacing: CGFloat = 9

    // MARK: - Actions - Presentation

    var body: some View {
        HStack(spacing: Self.spacing) {
            ForEach(0..<3, id: \.self) { _ in
                Circle()
                    .fill(Color.primary.opacity(0.28))
                    .frame(width: Self.diameter, height: Self.diameter)
            }
        }
        .padding(.leading, BrowserLayoutPlan.windowButtonsStart - BrowserLayoutGrid.inset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .accessibilityHidden(true)
    }
}
