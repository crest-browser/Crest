import SwiftUI

/// The newest downloads, listed up from the Library button when the pointer
/// rests on it (``BrowserSidebarLibraryFlyoutRow``). Each row opens its file,
/// or picks it up under the pointer.
///
/// While the button piles up new files, those files are the list's: they
/// rise out of the pile into their rows, the newest into the bottom row,
/// which lies over the button, and the list comes in around them
/// (``BrowserSidebarLibraryStack``). An Open Library row tops the list, since
/// the button itself now opens the file. Otherwise the list stands above the
/// button, which still opens the Library. The newest downloads stand nearest
/// the button.
struct BrowserSidebarLibraryFlyout: View {
    // MARK: - Types

    /// Where the Library button lies, so the list can grow out of it.
    struct CornerAnchor: PreferenceKey {
        static let defaultValue: Anchor<CGRect>? = nil

        static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
            value = value ?? nextValue()
        }
    }

    /// Where each row keeps its file's picture, so a piled file can land
    /// there.
    struct RowAnchors: PreferenceKey {
        static let defaultValue: [UUID: Anchor<CGRect>] = [:]

        static func reduce(value: inout [UUID: Anchor<CGRect>], nextValue: () -> [UUID: Anchor<CGRect>]) {
            value.merge(nextValue()) { current, _ in current }
        }
    }

    // MARK: - Static Variables

    /// The rounding of a row's highlight: the sidebar's own rows', which the
    /// list's corners follow at its inset, so the two curves keep one centre.
    static var rowCornerRadius: CGFloat {
        BrowserSidebarMetrics.layerCornerRadius(depth: 1)
    }

    /// The room between the list's edge and its rows, as a sidebar layer
    /// holds its rows.
    private static let inset = BrowserSidebarMetrics.containerPadding
    /// The room between the list and the button it stands above.
    private static let gap = CrestSpacing.extraSmall

    // MARK: - Variables

    /// The shown Space's downloads as the corner offers them.
    let downloads: BrowserSidebarLibraryCorner
    /// The Library button's frame in the space the list is laid out in.
    let corner: CGRect
    /// The size of the space the list is laid out in.
    let space: CGSize
    let presentation: BrowserSidebarLibraryFlyoutPresentation
    let openLibrary: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lastRowHeight: CGFloat = 0
    /// Whether the files have reached their rows, and the list has come in
    /// around them.
    @State private var hasLanded = false

    // MARK: - Actions - Drawing

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: BrowserSidebarMetrics.layerCornerRadius(), style: .continuous)
        VStack(spacing: 0) {
            if !downloads.stacked.isEmpty {
                openLibraryRow
            }
            ForEach(rows, id: \.id) { file in
                BrowserSidebarLibraryFlyoutRow(
                    file: file, isPiled: downloads.stacked.contains { $0.id == file.id },
                    isCarried: presentation.carriedID == file.id,
                    hand: downloads.hand(for: file, presentation: presentation)
                )
                .onGeometryChange(for: CGFloat.self) {
                    $0.size.height
                } action: { height in
                    if file.id == rows.last?.id { lastRowHeight = height }
                }
            }
        }
        .padding(Self.inset)
        .frame(width: max(0, space.width - 2 * margin))
        .crestFloatingFlyoutStyle(in: shape)
        .crestElevation(.panel)
        // The list comes in around the files, which stay whole as they move.
        .opacity(hasLanded ? 1 : 0)
        .onHover(perform: presentation.pointerOnList)
        .onAppear {
            withAnimation(CrestMotion.utilityFanReveal.unlessReducingMotion(reduceMotion)) { hasLanded = true }
        }
        // Grows up from its bottom, which a frame as tall as the space down to
        // it holds in place.
        .frame(maxWidth: .infinity)
        .frame(height: max(0, bottom), alignment: .bottom)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var openLibraryRow: some View {
        Button(action: openLibrary) {
            HStack(spacing: BrowserUtilityListMetrics.iconSpacing) {
                Image(systemName: "books.vertical")
                    .font(.system(size: 15, weight: .medium))
                    .frame(
                        width: BrowserSidebarLibraryFlyoutRow.pictureStyle.iconSize,
                        height: BrowserUtilityListMetrics.iconSize)
                Text("Open Library")
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.leading, BrowserUtilityListMetrics.contentInset)
            .padding(.trailing, CrestSpacing.extraSmall)
            .padding(.vertical, CrestSpacing.small)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .crestHoverSurface(cornerRadius: Self.rowCornerRadius)
        .accessibilityIdentifier("library-flyout-open-library")
    }

    /// The rows from the top, so the file nearest the button stands lowest.
    private var rows: [DownloadState] {
        downloads.listed.reversed()
    }

    // MARK: - Actions - Placement

    /// How far the list's edges lie in from the sidebar's, as its other
    /// layers do.
    private var margin: CGFloat {
        BrowserSidebarMetrics.layerInset
    }

    /// Where the list's bottom lies: with its last row's middle on the
    /// button's, over the newest piled file, as far as the sidebar's margin
    /// allows, or just above the button.
    private var bottom: CGFloat {
        guard !downloads.stacked.isEmpty else { return corner.minY - Self.gap }
        return min(corner.midY + lastRowHeight / 2 + Self.inset, space.height - margin)
    }
}
