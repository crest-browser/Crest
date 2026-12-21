import SwiftUI

/// The newest downloads, listed out of the Library button when the pointer
/// rests on it (``BrowserSidebarLibraryFlyoutRow``). Each row opens its file,
/// or picks it up under the pointer.
///
/// The list grows toward the window's free room, as the Extensions list
/// does: up from a button in the lower half of its region, down from one in
/// the upper half. In a side it spans the side; beside a rail it opens next
/// to the rail, level with the button; from a bar or the address field it
/// drops from the button, its end lined up with the button's toward the
/// middle.
///
/// While the button piles up new files, those files are the list's: they
/// rise out of the pile into their rows, the newest into the row that lies
/// over the button, and the list comes in around them
/// (``BrowserSidebarLibraryStack``). An Open Library row stands farthest from
/// the button, since the button itself now opens the file. Otherwise the list
/// stands clear of the button, which still opens the Library. The newest
/// downloads stand nearest the button.
struct BrowserSidebarLibraryFlyout: View {
    // MARK: - Types

    /// How the list leaves its button, as the button stands.
    struct Opening: Equatable {
        /// Across the side that holds the button, as wide as the side.
        static let across = Opening(spansSide: true, isBeside: false)
        /// Beside the rail that holds the button, level with it.
        static let beside = Opening(spansSide: false, isBeside: true)
        /// Dropping from a button in a bar or the address field.
        static let drop = Opening(spansSide: false, isBeside: false)

        /// Whether the list spans the side that holds the button.
        let spansSide: Bool
        /// Whether the list opens beside the button's rail rather than
        /// toward the page across its own region.
        let isBeside: Bool
    }

    /// Where the Library button lies and how the list leaves it.
    struct Corner {
        let bounds: Anchor<CGRect>
        let opening: Opening
    }

    /// Where the Library button lies, so the list can grow out of it.
    struct CornerAnchor: PreferenceKey {
        static let defaultValue: Corner? = nil

        static func reduce(value: inout Corner?, nextValue: () -> Corner?) {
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
    /// The room between the list and the button it stands clear of.
    private static let gap = CrestSpacing.extraSmall

    // MARK: - Variables

    /// The shown Space's downloads as the corner offers them.
    let downloads: BrowserSidebarLibraryCorner
    /// The Library button's frame in the space the list is laid out in.
    let corner: CGRect
    /// How the list leaves the button.
    let opening: Opening
    /// The size of the space the list is laid out in.
    let space: CGSize
    /// Whether that space stands against the window's leading edge, so a
    /// list beside a rail opens away from it.
    let standsAtLeadingEdge: Bool
    let presentation: BrowserSidebarLibraryFlyoutPresentation
    let openLibrary: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// How tall the row nearest the button stands.
    @State private var nearestRowHeight: CGFloat = 0
    /// Whether the files have reached their rows, and the list has come in
    /// around them.
    @State private var hasLanded = false

    // MARK: - Actions - Drawing

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: BrowserSidebarMetrics.layerCornerRadius(), style: .continuous)
        VStack(spacing: 0) {
            if growsUp, !downloads.stacked.isEmpty {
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
                    if file.id == nearestRowID { nearestRowHeight = height }
                }
            }
            if !growsUp, !downloads.stacked.isEmpty {
                openLibraryRow
            }
        }
        .padding(Self.inset)
        .frame(width: max(0, width))
        .crestFloatingFlyoutStyle(in: shape)
        .crestElevation(.panel)
        // The list comes in around the files, which stay whole as they move.
        .opacity(hasLanded ? 1 : 0)
        .onHover(perform: presentation.pointerOnList)
        .onAppear {
            withAnimation(CrestMotion.utilityFanReveal.unlessReducingMotion(reduceMotion)) { hasLanded = true }
        }
        // Grows away from the edge nearest the button, which a frame as
        // large as the space holds in place.
        .offset(x: leadingX, y: growsUp ? nearEdge - space.height : nearEdge)
        .frame(width: space.width, height: space.height, alignment: growsUp ? .bottomLeading : .topLeading)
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

    /// The rows from the top, so the file nearest the button stands nearest
    /// it: lowest where the list grows up, highest where it grows down.
    private var rows: [DownloadState] {
        growsUp ? downloads.listed.reversed() : downloads.listed
    }

    /// The row nearest the button, which lies over it while files pile.
    private var nearestRowID: UUID? {
        downloads.listed.first?.id
    }

    // MARK: - Actions - Placement

    /// How far the list's edges lie in from its region's, as the sidebar's
    /// other layers do.
    private var margin: CGFloat {
        BrowserSidebarMetrics.layerInset
    }

    /// Whether the list grows up from a button in the lower half of its
    /// region, as from a sidebar's foot or a bottom bar, rather than down.
    private var growsUp: Bool {
        corner.midY > space.height / 2
    }

    /// How wide the list stands: as wide as the side it spans, or, beside a
    /// rail or dropping from a bar, as wide as the Extensions list there.
    private var width: CGFloat {
        if opening.spansSide { return space.width - 2 * margin }
        if opening.isBeside { return BrowserLayoutExtensionsList.leastWidth }
        return min(BrowserLayoutExtensionsList.leastWidth, max(corner.width, space.width - 2 * margin))
    }

    /// Where the list's leading edge lies: in from the side it spans, beside
    /// the rail away from the window's edge, or with its end lined up with
    /// the button's toward the region's middle.
    private var leadingX: CGFloat {
        if opening.spansSide { return margin }
        if opening.isBeside {
            return standsAtLeadingEdge ? corner.maxX + margin : corner.minX - margin - width
        }
        let x = corner.midX > space.width / 2 ? corner.maxX - width : corner.minX
        return min(max(margin, x), max(margin, space.width - margin - width))
    }

    /// Where the list's edge nearest the button lies: with the nearest row's
    /// middle on the button's, over the newest piled file, and level with
    /// the button beside a rail, as far as the region's margin allows; or
    /// else just clear of the button.
    private var nearEdge: CGFloat {
        if !downloads.stacked.isEmpty || opening.isBeside {
            let reach = nearestRowHeight / 2 + Self.inset
            return growsUp
                ? min(corner.midY + reach, space.height - margin)
                : max(corner.midY - reach, margin)
        }
        return growsUp ? corner.minY - Self.gap : corner.maxY + Self.gap
    }
}
