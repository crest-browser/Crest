import SwiftUI

/// The Space Selector's list: the control's own plate grown into every Space
/// to pick from, drawn over the region that holds the Selector.
///
/// The plate grows toward the free room, up from the foot and down from the
/// top, at least ``leastWidth`` wide, and its header is the control's own
/// row, which stays put. Down a rail it opens beside the rail, level with the
/// cell. The Spaces list in the Space Manager's order, a primary Space's
/// Sub-Spaces set in under it. The rows come in after the plate, nearest the
/// control first, and fade before it folds back.
struct BrowserLayoutSpaceSelectorList: View {
    // MARK: - Types

    /// A row of the list: a Space, set in when it is a Sub-Space.
    private struct Row: Identifiable {
        let space: BrowserSpaceIdentity
        let isSubSpace: Bool

        var id: UUID { space.id }
    }

    // MARK: - Static Variables

    static let leastWidth: CGFloat = 212
    static let rowHeight: CGFloat = 32
    static let rowCrestSize: CGFloat = 18
    /// How far the plate's rows stand inside it.
    static let inset: CGFloat = 4
    /// How far a Sub-Space's row stands in under its primary.
    static let subSpaceIndent: CGFloat = 14
    /// How far a row comes from as it settles into place.
    static let settleDistance: CGFloat = 10
    /// The room kept between the plate and the region's ends.
    static let margin: CGFloat = 8
    /// How tall the rows may stand across a bar, which keeps no room of its
    /// own for them: ten and a half rows, so a longer list shows it scrolls.
    static let barRowsHeight: CGFloat = rowHeight * 10.5
    /// The plate's shade of the Space's colour, as a share of it.
    static let plateShade = 0.62

    // MARK: - Variables

    let browser: BrowserStore
    let presentation: BrowserLayoutSpaceSelectorPresentation
    /// The closed control's frame and form, in the space the list is laid
    /// out in.
    let control: CGRect
    let form: BrowserLayoutPieceForm
    /// The size of the space the list is laid out in, and whether it stands
    /// against the window's leading edge, so a rail's list opens away from it.
    let space: CGSize
    /// Where that space stands in the window.
    let region: CGRect
    let standsAtLeadingEdge: Bool
    let selectSpace: (UUID) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var selection
    @State private var isGrown = false
    @State private var showsRows = false

    private var shown: BrowserSpaceIdentity? {
        browser.shownSpace.map(BrowserSpaceIdentity.init(space:))
    }

    /// The Spaces in the Space Manager's order, each primary's Sub-Spaces
    /// set in under it.
    private var rows: [Row] {
        let spaces = browser.availableSpaces.map(BrowserSpaceIdentity.init(space:))
        return spaces.indices.map { index in
            Row(space: spaces[index], isSubSpace: index > 0 && spaces[index - 1].profileID == spaces[index].profileID)
        }
    }

    /// Whether the list grows up from a control in the lower half of its
    /// region, as from a foot, rather than down.
    private var growsUp: Bool { control.midY > space.height / 2 }

    private var headerHeight: CGFloat { BrowserLayoutPlan.fieldHeight }

    // MARK: - Actions - Drawing

    var body: some View {
        let rows = rows
        let rowsHeight = rowsHeight(for: rows.count)
        let open = openFrame(rowsHeight: rowsHeight)
        let frame = isGrown || reduceMotion ? open : control
        ZStack(alignment: .topLeading) {
            plate(rows: rows, rowsHeight: rowsHeight, open: open)
                // The rows keep their places as the plate uncovers them.
                .offset(x: open.minX - frame.minX)
                .frame(width: frame.width, height: frame.height, alignment: growsUp ? .bottomLeading : .topLeading)
                .clipShape(BrowserLayoutSpaceSelector.fieldShape)
                .background { plateSurface }
                .opacity(reduceMotion && !isGrown ? 0 : 1)
                .position(x: frame.midX, y: frame.midY)
        }
        .frame(width: space.width, height: space.height, alignment: .topLeading)
        .environment(\.colorScheme, .dark)
        .animation(plateAnimation, value: isGrown)
        .onChange(of: open, initial: true) { _, open in
            presentation.plateFrame = open.offsetBy(dx: region.minX, dy: region.minY)
        }
        .onAppear {
            isGrown = presentation.phase.isGrown
            showsRows = presentation.phase.showsRows
        }
        .onChange(of: presentation.phase) { _, phase in
            isGrown = phase.isGrown
            showsRows = phase.showsRows
        }
        .onChange(of: browser.selectedSpaceID) { _, _ in
            // A Space shown from elsewhere closes the list.
            if presentation.isOpen { presentation.close() }
        }
    }

    private var plateAnimation: Animation {
        reduceMotion ? CrestMotion.reducedMotionFade : CrestMotion.plateMorph
    }

    /// The Space's colour in shade under the plate, with its shadow, filling
    /// in as the plate grows.
    private var plateSurface: some View {
        let shape = BrowserLayoutSpaceSelector.fieldShape
        let color = browser.shownSpace?.settings.look.primaryColor ?? SpaceBranding.fallbackColor
        return
            shape
            .fill(
                BrandColor(
                    red: color.red * Self.plateShade, green: color.green * Self.plateShade,
                    blue: color.blue * Self.plateShade, alpha: 1
                ).color
            )
            // It takes the next Space's colour as the window switches.
            .animation(CrestMotion.spaceSwipe.unlessReducingMotion(reduceMotion), value: browser.selectedSpaceID)
            .overlay { shape.strokeBorder(CrestColor.subtleBorder, lineWidth: 0.5) }
            .opacity(isGrown ? 1 : 0)
            .shadow(color: .black.opacity(isGrown ? 0.5 : 0), radius: isGrown ? 20 : 0, y: isGrown ? 14 : 0)
    }

    /// The header, the hairline and the rows, laid out at the list's full
    /// size, so the plate uncovers them as it grows.
    private func plate(rows: [Row], rowsHeight: CGFloat, open: CGRect) -> some View {
        VStack(spacing: 0) {
            if growsUp {
                list(rows: rows, height: rowsHeight)
                Divider()
                header
            } else {
                header
                Divider()
                list(rows: rows, height: rowsHeight)
            }
        }
        .frame(width: open.width, height: open.height)
    }

    /// The control's row: the shown Space and the chevron, where the control
    /// stands.
    private var header: some View {
        Button(action: presentation.close) {
            HStack(spacing: 0) {
                if let shown {
                    HStack(
                        spacing: BrowserLayoutSpaceSelector.nameInset - BrowserLayoutSpaceSelector.crestInset
                            - BrowserLayoutSpaceSelector.crestSize
                    ) {
                        BrowserSpaceSymbolArtwork(
                            identity: shown, size: BrowserLayoutSpaceSelector.crestSize, lockSize: 5)
                        Text(shown.name)
                            .font(CrestTypography.label)
                            .lineLimit(1)
                    }
                    .padding(.leading, BrowserLayoutSpaceSelector.crestInset)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.up.chevron.down")
                    .font(CrestTypography.compactControlGlyph)
                    .imageScale(.small)
                    .foregroundStyle(.secondary)
                    .padding(.trailing, BrowserLayoutSpaceSelector.chevronInset)
            }
            .frame(height: headerHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// Every Space, scrolling where they outgrow the room.
    private func list(rows: [Row], height: CGFloat) -> some View {
        ScrollViewReader { reader in
            ScrollView(.vertical) {
                VStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                        rowButton(row, order: growsUp ? rows.count - 1 - index : index)
                    }
                }
                .padding(Self.inset)
            }
            .scrollIndicators(.never)
            .scrollDisabled(rowsHeight(for: rows.count) >= contentHeight(for: rows.count))
            .frame(height: height)
            .onAppear {
                if let id = shown?.id { reader.scrollTo(id, anchor: .center) }
            }
        }
    }

    /// One Space's row, coming in `order` rows from the control.
    private func rowButton(_ row: Row, order: Int) -> some View {
        let isSelected = row.id == (presentation.pickedID ?? shown?.id)
        return Button {
            presentation.pick(row.id, select: selectSpace)
        } label: {
            HStack(spacing: 10) {
                BrowserSpaceSymbolArtwork(identity: row.space, size: Self.rowCrestSize, lockSize: 5)
                    .frame(width: Self.rowCrestSize, height: Self.rowCrestSize)
                Text(row.space.name)
                    .font(CrestTypography.label)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.leading, (row.isSubSpace ? Self.subSpaceIndent : 0) + 7)
            .frame(height: Self.rowHeight)
            .contentShape(Rectangle())
            .crestHoverSurface(cornerRadius: CrestRadius.compact)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: CrestRadius.compact, style: .continuous)
                        .fill(CrestColor.selection)
                        .matchedGeometryEffect(id: "selection", in: selection)
                }
            }
        }
        .buttonStyle(.plain)
        .id(row.id)
        .opacity(showsRows ? 1 : 0)
        .offset(y: showsRows || reduceMotion ? 0 : (growsUp ? Self.settleDistance : -Self.settleDistance))
        .animation(
            showsRows
                ? (reduceMotion ? CrestMotion.reducedMotionFade : CrestMotion.plateRowIn(order + 2))
                : CrestMotion.plateRowsOut,
            value: showsRows
        )
        .animation(CrestMotion.plateSelection.unlessReducingMotion(reduceMotion), value: presentation.pickedID)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: - Actions - Sizing

    /// How tall `count` rows stand with the room inside the plate.
    private func contentHeight(for count: Int) -> CGFloat {
        CGFloat(count) * Self.rowHeight + 2 * Self.inset
    }

    /// How tall the rows stand: all of them, or as many as the room the list
    /// grows into holds.
    private func rowsHeight(for count: Int) -> CGFloat {
        let room: CGFloat
        if form.isAcross && !form.isInSide {
            room = Self.barRowsHeight
        } else if form.isRail {
            room = space.height - 2 * Self.margin - headerHeight - 1
        } else if growsUp {
            room = control.maxY - Self.margin - headerHeight - 1
        } else {
            room = space.height - control.minY - Self.margin - headerHeight - 1
        }
        return min(contentHeight(for: count), max(Self.rowHeight * 3, room))
    }

    /// Where the plate stands once grown: from the control's row toward the
    /// free room, at least ``leastWidth`` wide and within the region, or
    /// beside a rail, level with its cell.
    private func openFrame(rowsHeight: CGFloat) -> CGRect {
        let height = headerHeight + 1 + rowsHeight
        let width = max(control.width, Self.leastWidth)
        let x: CGFloat
        let headerY: CGFloat
        if form.isRail {
            x = standsAtLeadingEdge ? control.maxX + Self.margin : control.minX - Self.margin - width
            headerY = control.midY - headerHeight / 2
        } else {
            let reach = max(Self.margin, space.width - Self.margin - width)
            x = width > control.width ? min(max(Self.margin, control.minX), reach) : control.minX
            headerY = control.minY
        }
        let y = growsUp ? headerY + headerHeight - height : headerY
        return CGRect(x: x, y: y, width: width, height: height)
    }
}
