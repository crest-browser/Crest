import SwiftUI

/// What a Library tile shows: a picture of the page or file on a card, then
/// its name, led by the page's icon where it has one, and a line under it.
struct BrowserUtilityGridTileLabel<Picture: View, Badge: View>: View {
    // MARK: - Static Variables

    private static var pictureHeight: CGFloat { 84 }
    /// The picture lies one container inside its tile, its corners
    /// concentric with the tile's.
    private static var pictureRadius: CGFloat { BrowserSidebarMetrics.layerCornerRadius(depth: 1) }
    private static var titleSize: CGFloat { 12 }

    // MARK: - Variables

    let title: String
    let subtitle: Text
    let picture: Picture
    let badge: Badge

    // MARK: - Initializers

    init(
        title: String,
        subtitle: Text,
        @ViewBuilder picture: () -> Picture,
        @ViewBuilder badge: () -> Badge
    ) {
        self.title = title
        self.subtitle = subtitle
        self.picture = picture()
        self.badge = badge()
    }

    // MARK: - Actions - Drawing

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            let card = RoundedRectangle(cornerRadius: Self.pictureRadius, style: .continuous)
            picture
                .frame(minWidth: 0, maxWidth: .infinity)
                .frame(height: Self.pictureHeight)
                .background(.quaternary, in: card)
                .clipShape(card)
                .overlay {
                    card.strokeBorder(CrestBrandTheme.line, lineWidth: CrestLayout.hairline)
                }

            HStack(spacing: CrestSpacing.extraSmall + CrestSpacing.extraExtraSmall) {
                badge
                Text(title)
                    .font(CrestTypography.sans(Self.titleSize))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
            }
            .padding(.top, CrestSpacing.extraSmall + CrestSpacing.extraExtraSmall)

            subtitle
                .font(CrestTypography.compactMetadata)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .padding(.top, CrestSpacing.extraExtraSmall)
        }
        .padding(BrowserSidebarMetrics.containerPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
    }
}
