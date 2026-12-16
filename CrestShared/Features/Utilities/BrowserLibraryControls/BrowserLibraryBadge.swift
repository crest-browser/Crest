import SwiftUI

/// Badges identify the records behind a single page or file in either layout.
struct BrowserLibraryBadge: View {
    let item: BrowserUtilityListItem

    var body: some View {
        HStack(spacing: 0) {
            switch item {
            case .archive(_, _, let visit):
                if visit != nil { badge(.history, tint: CrestBrandTheme.accentText) }
                badge(.archive, tint: CrestBrandTheme.label)
            case .history:
                badge(.history, tint: CrestBrandTheme.accentText)
            case .download:
                badge(.downloads, tint: CrestColor.success)
            }
        }
        .offset(x: CrestSpacing.extraSmall, y: CrestSpacing.extraSmall)
        .allowsHitTesting(false)
    }

    private func badge(_ surface: BrowserUtilitySurface, tint: Color) -> some View {
        Image(systemName: surface.systemImage)
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: 15, height: 15)
            .background(CrestBrandTheme.surface, in: Circle())
            .accessibilityLabel(Text(surface.title))
    }
}
