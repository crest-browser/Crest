import SwiftUI

/// An empty group in the layout editor: a quiet dashed outline round a plus,
/// where a button dropped goes in.
struct BrowserLayoutEditorGroupMark: View {
    // MARK: - Static Variables

    private static let symbolSize: CGFloat = 11
    /// How far the outline stands in from the plate's edge.
    private static let inset: CGFloat = 1

    // MARK: - Actions - Presentation

    var body: some View {
        BrowserPinnedTabPlace(cornerRadius: BrowserLayoutPlan.plateRadius)
            .overlay {
                Image(systemName: "plus")
                    .font(.system(size: Self.symbolSize, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(Self.inset)
            .accessibilityHidden(true)
    }
}
