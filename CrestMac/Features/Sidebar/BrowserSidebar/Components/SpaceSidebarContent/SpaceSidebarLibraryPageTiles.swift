import SwiftUI

/// The Library's pages, as tiles under its search: each opens somewhere of
/// its own, as the mark at its end says, the Space manager over the window or
/// a tab, and the Library stays open beside it. They stand
/// apart from the row that picks what the Library lists, since each is a
/// place to go rather than a filter. A sidebar too narrow for the names shows
/// their symbols.
struct SpaceSidebarLibraryPageTiles: View {
    // MARK: - Variables

    let open: (BrowserLibraryPage) -> Void

    /// The Space picker's compact track, as tall as the address field.
    private var style: CrestSpaceIconPickerStyle {
        CrestSpaceIconPickerStyle.compact.rounded(CGFloat(BrowserDeviceAppearanceStore.shared.sidebarCornerRadius))
    }

    var body: some View {
        let style = style
        ViewThatFits(in: .horizontal) {
            tiles(showsTitles: true, style: style)
            tiles(showsTitles: false, style: style)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Library Pages")
    }

    // MARK: - Actions - Drawing

    private func tiles(showsTitles: Bool, style: CrestSpaceIconPickerStyle) -> some View {
        HStack(spacing: CrestSpacing.extraSmall) {
            ForEach(BrowserLibraryPage.all) { page in
                tile(page, showsTitle: showsTitles, style: style)
            }
        }
    }

    private func tile(_ page: BrowserLibraryPage, showsTitle: Bool, style: CrestSpaceIconPickerStyle) -> some View {
        Button {
            open(page)
        } label: {
            HStack(spacing: CrestSpacing.small) {
                Image(systemName: page.systemImage)
                    .accessibilityHidden(true)
                if showsTitle {
                    Text(page.title)
                        .fontWeight(.medium)
                        .lineLimit(1)
                        .fixedSize()
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.up.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
            }
            .font(.callout)
            .padding(.horizontal, CrestSpacing.medium)
            .frame(maxWidth: .infinity, alignment: showsTitle ? .leading : .center)
            .frame(height: style.height)
            .contentShape(.rect)
        }
        .buttonStyle(
            CrestChromeButtonStyle(
                controlSize: nil, cornerRadius: style.cornerRadius(forHeight: style.height),
                showsRestingFill: true)
        )
        .help(Text(page.title))
        .accessibilityLabel(Text(page.title))
        .accessibilityIdentifier("library-page-\(page.name)")
    }
}
