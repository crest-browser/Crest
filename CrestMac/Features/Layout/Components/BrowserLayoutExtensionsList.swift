import SwiftUI

/// The Extensions button's list: the button's own plate grown into every
/// extension the shown Space has, drawn over the region that holds the
/// button, as the Space Selector's plate grows into its list.
///
/// In a side the plate takes the side's width, its header the button's own
/// row, the button lit where it stands, and grows toward the free room: down
/// from the top, up from the foot. Down a rail it opens beside the rail,
/// level with the button. Under a bar, and held in the address field, it
/// drops below the button, or above it from the bottom, at least
/// ``leastWidth`` wide, and the button stays lit. The rows come in after the
/// plate, nearest the button first, and fade before it folds back.
struct BrowserLayoutExtensionsList: View {
    // MARK: - Static Variables

    static let leastWidth: CGFloat = 300
    /// The room kept between the plate and the region's ends.
    static let margin: CGFloat = 8
    /// The room between a bar's button and the plate that drops from it.
    static let dropGap: CGFloat = 6
    /// How tall one of the list's rows stands, which the plate measures its
    /// room by.
    static let rowHeight: CGFloat = 40
    /// How tall the rows may stand under a bar, which keeps no room of its
    /// own for them: ten and a half rows, so a longer list shows it scrolls.
    static let barRowsHeight: CGFloat = rowHeight * 10.5
    static let titleInset: CGFloat = 14

    // MARK: - Variables

    let context: BrowserLayoutPieceContext
    let presentation: BrowserLayoutPlatePresentation
    /// The button's frame and form, in the space the list is laid out in.
    let control: CGRect
    let form: BrowserLayoutPieceForm
    /// The size of the space the list is laid out in, and whether it stands
    /// against the window's leading edge, so a rail's list opens away from it.
    let space: CGSize
    /// Where that space stands in the window.
    let region: CGRect
    let standsAtLeadingEdge: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isGrown = false
    @State private var showsRows = false

    private var browser: BrowserStore { context.model.browser }

    /// Whether the plate drops from the button rather than growing round
    /// it: under a bar, or from the address field that holds it.
    private var drops: Bool { form.isAcross && !form.isInSide }

    /// Whether the list grows up from a button in the lower half of its
    /// region, as from a foot or a bottom bar, rather than down.
    private var growsUp: Bool { control.midY > space.height / 2 }

    private var headerHeight: CGFloat { drops ? 0 : BrowserLayoutPlan.fieldHeight }

    // MARK: - Actions - Drawing

    var body: some View {
        if let shown = browser.shownSpace {
            let page = context.page(shownIn: shown)
            let contentHeight = BrowserEngineExtensionsList.height(of: shown, page: page, browser: browser)
            let rowsHeight = rowsHeight(for: contentHeight)
            let open = openFrame(rowsHeight: rowsHeight)
            let frame = isGrown || reduceMotion ? open : control
            ZStack(alignment: .topLeading) {
                plate(shown, page: page, contentHeight: contentHeight, rowsHeight: rowsHeight, open: open)
                    // The rows keep their places as the plate uncovers them.
                    .offset(
                        x: open.minX - frame.minX, y: growsUp ? open.maxY - frame.maxY : open.minY - frame.minY
                    )
                    .frame(width: frame.width, height: frame.height, alignment: growsUp ? .bottomLeading : .topLeading)
                    .clipShape(BrowserLayoutSpaceSelector.fieldShape)
                    .background { BrowserLayoutPlateSurface(browser: browser, isGrown: isGrown) }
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
                // Another Space's extensions are its own, so showing it
                // closes the list.
                if presentation.isOpen { presentation.close() }
            }
        }
    }

    private var plateAnimation: Animation {
        reduceMotion ? CrestMotion.reducedMotionFade : CrestMotion.plateMorph
    }

    /// The header, the hairline and the rows, laid out at the list's full
    /// size, so the plate uncovers them as it grows.
    private func plate(
        _ shown: SpaceModel, page: BrowserPage?, contentHeight: CGFloat, rowsHeight: CGFloat, open: CGRect
    ) -> some View {
        VStack(spacing: 0) {
            if drops {
                list(shown, page: page, contentHeight: contentHeight, rowsHeight: rowsHeight)
            } else if growsUp {
                list(shown, page: page, contentHeight: contentHeight, rowsHeight: rowsHeight)
                Divider()
                header(open: open)
            } else {
                header(open: open)
                Divider()
                list(shown, page: page, contentHeight: contentHeight, rowsHeight: rowsHeight)
            }
        }
        .frame(width: open.width, height: open.height)
    }

    /// The button's row: the list's title, and the button lit where it
    /// stands, which closes the list.
    private func header(open: CGRect) -> some View {
        Button(action: presentation.close) {
            ZStack(alignment: .leading) {
                Text(LayoutPieceKind.extensions.title)
                    .font(CrestTypography.label.weight(.semibold))
                    .padding(.leading, Self.titleInset)
                if !form.isRail {
                    // Over the button itself, which the plate covers.
                    Image(systemName: LayoutPieceKind.extensions.symbol)
                        .frame(width: control.width, height: control.height)
                        .background {
                            RoundedRectangle(cornerRadius: CrestRadius.compact, style: .continuous)
                                .fill(CrestColor.selection)
                        }
                        .offset(x: control.minX - open.minX)
                }
            }
            .frame(width: open.width, height: headerHeight, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// Every extension, scrolling where they outgrow the room.
    private func list(_ shown: SpaceModel, page: BrowserPage?, contentHeight: CGFloat, rowsHeight: CGFloat)
        -> some View
    {
        ScrollView(.vertical) {
            BrowserEngineExtensionsList(
                space: shown, page: page, browser: browser, control: presentation.controlFrame, growsUp: growsUp,
                showsRows: showsRows, close: presentation.close(then:))
        }
        .scrollIndicators(.never)
        .scrollDisabled(rowsHeight >= contentHeight)
        .frame(height: rowsHeight)
    }

    // MARK: - Actions - Sizing

    /// How tall the rows stand: all of them, or as many as the room the list
    /// grows into holds.
    private func rowsHeight(for contentHeight: CGFloat) -> CGFloat {
        let room: CGFloat
        if drops {
            let free = growsUp ? control.minY : space.height - control.maxY
            room = min(Self.barRowsHeight, free - Self.dropGap - Self.margin)
        } else if form.isRail {
            room = space.height - 2 * Self.margin - headerHeight - 1
        } else if growsUp {
            room = control.midY + headerHeight / 2 - Self.margin - headerHeight - 1
        } else {
            room = space.height - (control.midY - headerHeight / 2) - Self.margin - headerHeight - 1
        }
        return min(contentHeight, max(Self.rowHeight * 3, room))
    }

    /// Where the plate stands once grown: dropped from the button, across
    /// the side from the button's row toward the free room, or beside a
    /// rail, level with its button.
    private func openFrame(rowsHeight: CGFloat) -> CGRect {
        if drops {
            let width = min(Self.leastWidth, max(control.width, space.width - 2 * Self.margin))
            // Its end lines up with the button's toward the region's middle.
            let x = control.midX > space.width / 2 ? control.maxX - width : control.minX
            let reach = max(Self.margin, space.width - Self.margin - width)
            let y = growsUp ? control.minY - Self.dropGap - rowsHeight : control.maxY + Self.dropGap
            return CGRect(x: min(max(Self.margin, x), reach), y: y, width: width, height: rowsHeight)
        }
        let height = headerHeight + 1 + rowsHeight
        let width: CGFloat
        let x: CGFloat
        if form.isRail {
            width = Self.leastWidth
            x = standsAtLeadingEdge ? control.maxX + Self.margin : control.minX - Self.margin - width
        } else {
            width = max(control.width, space.width - 2 * BrowserLayoutGrid.inset)
            x = BrowserLayoutGrid.inset
        }
        let headerY = control.midY - headerHeight / 2
        let y = growsUp ? headerY + headerHeight - height : headerY
        return CGRect(x: x, y: y, width: width, height: height)
    }
}
