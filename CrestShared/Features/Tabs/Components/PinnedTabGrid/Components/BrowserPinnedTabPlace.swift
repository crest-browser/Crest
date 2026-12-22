import SwiftUI

/// A place for a pin: the dashed outline the layout editor draws where a
/// piece has room for a pin that none fills, and that the drop zone of a
/// piece with no pins stands in while a tab is carried.
struct BrowserPinnedTabPlace: View {
    // MARK: - Variables

    let cornerRadius: CGFloat
    /// Whether a tab may be dropped here now, which fills the place as a
    /// dropped tab's slot is filled.
    var isOpen = false

    // MARK: - Actions - Presentation

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        shape
            .fill(.primary.opacity(isOpen ? CrestOpacity.dropSlot : 0))
            .overlay {
                shape.strokeBorder(
                    .primary.opacity(CrestOpacity.border),
                    style: StrokeStyle(lineWidth: 1, dash: CrestSpaceChipMetrics.dashPattern))
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
