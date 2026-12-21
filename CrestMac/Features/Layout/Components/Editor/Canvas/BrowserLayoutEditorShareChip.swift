import SwiftUI

/// The chip on the share line while it is dragged in the layout editor: the
/// part of their room each of the two pieces takes, the first's first.
/// Paper, as the size chip is.
struct BrowserLayoutEditorShareChip: View {
    // MARK: - Variables

    let share: BrowserLayoutShare

    // MARK: - Actions - Presentation

    var body: some View {
        Text(verbatim: "\(share.title) · \(share.other.title)")
            .font(.system(size: 11, weight: .semibold))
            .monospacedDigit()
            .foregroundStyle(CrestBrandPalette.ink)
            .padding(.horizontal, 8)
            .frame(height: BrowserLayoutEditorSizeChip.height)
            .background { Capsule().fill(CrestBrandPalette.paper) }
            .crestElevation(.control)
            .fixedSize()
            .accessibilityHidden(true)
    }
}
