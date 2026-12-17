import SwiftUI

/// A piece the layout editor can't show as it is, because it shows only
/// while it has something to show or holds nothing at all: an outline with
/// its symbol and, where there is room, its name.
struct BrowserLayoutPiecePlaceholder: View {
    // MARK: - Variables

    let kind: LayoutPieceKind
    let form: BrowserLayoutPieceForm

    // MARK: - Actions - Presentation

    var body: some View {
        Group {
            if form.isRail {
                Image(systemName: kind.symbol)
            } else {
                Label {
                    Text(kind.title)
                        .lineLimit(1)
                } icon: {
                    Image(systemName: kind.symbol)
                }
                .labelStyle(.titleAndIcon)
            }
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, minHeight: 28, maxHeight: form.isAcross ? .infinity : 36)
        .background {
            RoundedRectangle(cornerRadius: CrestRadius.compact, style: .continuous)
                .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, form.isAcross ? 4 : 0)
        .padding(.horizontal, form.isAcross || form.isRail ? 0 : BrowserSidebarMetrics.layerInset)
    }
}
