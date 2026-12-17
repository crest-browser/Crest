import SwiftUI

/// The window's buttons as the layout editor draws them: three lights where
/// the window's own stand, which hide while it edits.
struct BrowserLayoutWindowButtonsGlyph: View {
    // MARK: - Actions - Presentation

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<3, id: \.self) { _ in
                Circle()
                    .fill(Color.primary.opacity(0.28))
                    .frame(width: 12, height: 12)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityHidden(true)
    }
}
