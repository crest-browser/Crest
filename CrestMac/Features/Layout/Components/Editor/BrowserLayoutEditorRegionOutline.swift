import SwiftUI

/// A dashed outline around a region while it is edited.
struct BrowserLayoutEditorRegionOutline: View {
    // MARK: - Actions - Presentation

    var body: some View {
        RoundedRectangle(cornerRadius: CrestRadius.compact + 4, style: .continuous)
            .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            .foregroundStyle(.secondary)
            .padding(3)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
