import SwiftUI

/// The Library's pages on iPhone and iPad, as tiles above its picker: each
/// opens somewhere of its own, as the mark at its end says. Only Settings is
/// offered here, since the Space manager is the Mac's. They stand apart from
/// the row that picks what the Library lists, since each is a place to go
/// rather than a filter.
struct MobileLibraryPageTiles: View {
    // MARK: - Static Variables

    /// The pages the Library offers on iPhone and iPad, in its order.
    private static let pages = [BrowserLibraryPage.settings]

    // MARK: - Variables

    let open: (BrowserLibraryPage) -> Void

    /// The touch Space picker's track, with corners as round as the tabs'.
    private var style: CrestSpaceIconPickerStyle {
        CrestSpaceIconPickerStyle.touch.rounded(CGFloat(BrowserDeviceAppearanceStore.shared.sidebarCornerRadius))
    }

    var body: some View {
        let style = style
        HStack(spacing: CrestSpacing.extraSmall) {
            ForEach(Self.pages) { page in
                tile(page, style: style)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Library Pages")
    }

    // MARK: - Actions - Drawing

    private func tile(_ page: BrowserLibraryPage, style: CrestSpaceIconPickerStyle) -> some View {
        Button {
            open(page)
        } label: {
            HStack(spacing: CrestSpacing.small) {
                Image(systemName: page.systemImage)
                    .accessibilityHidden(true)
                Text(page.title)
                    .fontWeight(.medium)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.right")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            .font(.callout)
            .padding(.horizontal, CrestSpacing.medium)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: style.height)
            .contentShape(.rect)
        }
        .buttonStyle(
            CrestChromeButtonStyle(
                controlSize: nil, cornerRadius: style.cornerRadius(forHeight: style.height),
                showsRestingFill: true)
        )
        .accessibilityLabel(Text(page.title))
        .accessibilityIdentifier("library-page-\(page.name)")
    }
}
