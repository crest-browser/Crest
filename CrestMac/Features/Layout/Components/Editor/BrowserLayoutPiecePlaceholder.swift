import SwiftUI

/// A piece the layout editor can't show as it is, because it shows only
/// while it has something to show or holds nothing at all: a widget as a row
/// of its stack's card, the pinned extensions as their symbol and name, and
/// room as the way it stretches.
struct BrowserLayoutPiecePlaceholder: View {
    // MARK: - Variables

    let kind: LayoutPieceKind
    let form: BrowserLayoutPieceForm

    // MARK: - Actions - Presentation

    var body: some View {
        Group {
            if kind == .flexibleSpace {
                // Room squeezed narrower than its glyph shows as the gap it
                // keeps.
                ViewThatFits(in: .horizontal) {
                    Image(systemName: form.isAcross ? "arrow.left.and.right" : "arrow.up.and.down")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.tertiary)
                        .frame(minWidth: 24)
                    Color.clear
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .frame(minHeight: form.isAcross ? nil : 24)
            } else if form.isRail {
                Image(systemName: kind.symbol)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 30, height: 30)
            } else if kind.isConditional, !form.isAcross {
                widgetRow
            } else {
                Label {
                    Text(kind.title)
                        .lineLimit(1)
                } icon: {
                    Image(systemName: kind.symbol)
                }
                .labelStyle(.titleAndIcon)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8)
                .frame(maxWidth: .infinity, minHeight: 28, maxHeight: .infinity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(kind.title))
    }

    /// A widget as a row of the card its stack shares: its symbol on a tile
    /// and its name.
    private var widgetRow: some View {
        HStack(spacing: 10) {
            CrestIconTile(systemImage: kind.symbol, color: CrestBrandTheme.accent, size: 28, symbolSize: 13)
            Text(kind.title)
                .font(.callout.weight(.medium))
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, minHeight: BrowserLayoutPlan.unit)
    }
}
