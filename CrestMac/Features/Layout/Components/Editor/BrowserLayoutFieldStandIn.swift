import SwiftUI

/// The address field or the Site Controls as the layout editor draws them:
/// still, holding no page and none of its requests, so the editor never
/// becomes a second place a site's prompt opens from.
struct BrowserLayoutFieldStandIn: View {
    // MARK: - Variables

    let kind: LayoutPieceKind
    let form: BrowserLayoutPieceForm

    // MARK: - Actions - Presentation

    var body: some View {
        Group {
            if kind == .addressField, !form.isRail {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                    Text("Search or enter website")
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, minHeight: 30, maxHeight: 30)
                .background {
                    RoundedRectangle(cornerRadius: CrestRadius.compact + 2, style: .continuous)
                        .fill(Color.primary.opacity(0.07))
                }
                .padding(.horizontal, form.isAcross ? 0 : BrowserSidebarMetrics.layerInset)
            } else {
                Image(systemName: kind == .addressField ? "magnifyingglass" : kind.symbol)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 30, height: 30)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(kind.title))
    }
}
