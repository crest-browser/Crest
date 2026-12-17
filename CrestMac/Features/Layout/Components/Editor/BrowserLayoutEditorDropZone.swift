import SwiftUI

/// A closed edge, which a piece dropped on opens.
struct BrowserLayoutEditorDropZone: View {
    // MARK: - Variables

    let edge: LayoutEdge
    let isTargeted: Bool

    // MARK: - Actions - Presentation

    var body: some View {
        RoundedRectangle(cornerRadius: 10, style: .continuous)
            .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
            .foregroundStyle(isTargeted ? Color.accentColor : .secondary)
            .background {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.accentColor.opacity(isTargeted ? 0.18 : 0.06))
            }
            .overlay {
                Label {
                    Text(edge.title)
                } icon: {
                    Image(systemName: edge.symbol)
                }
                .font(.caption.weight(.medium))
                .labelStyle(.titleAndIcon)
                .rotationEffect(edge.isSide ? .degrees(-90) : .zero)
                .fixedSize()
                .foregroundStyle(isTargeted ? Color.accentColor : .secondary)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
