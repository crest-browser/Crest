import Combine
import SwiftUI

/// A side of a customized layout: its pieces down its column, the Space's own
/// pieces in the middle, and its button rows across it.
///
/// The side the sidebar's card holds keeps the Space pager, so the Space's
/// pinned tabs, title and open tabs slide with it as they always have. The
/// side across the window shows the shown Space's.
struct BrowserLayoutSideContent: View {
    // MARK: - Variables

    let side: BrowserLayoutPlan.Side
    let context: BrowserLayoutPieceContext
    /// Whether the side holds the Space pager.
    let holdsPager: Bool
    let tabPromotionNamespace: Namespace.ID

    @Environment(\.spacePagerPresentation) private var inheritedPagerPresentation
    @State private var standalonePagerPresentation = SpacePagerPresentation()
    @State private var sidebarBands = SpaceSidebarBands()
    @Environment(\.browserSidebarArrangement) private var arrangement
    @Environment(\.browserSidebarStagedPresentation) private var stagedPresentation
    /// The width the side is given, which may be less than its own.
    @State private var givenWidth: CGFloat?

    private var model: BrowserRootModel { context.model }
    private var spacePagerPresentation: SpacePagerPresentation {
        inheritedPagerPresentation ?? standalonePagerPresentation
    }

    /// The side as it draws: a wide side given too little room for its
    /// rows, as in full screen or a small window's editor, draws as a rail,
    /// so every piece stays in reach.
    private var shown: BrowserLayoutPlan.Side {
        guard !side.isRail, let givenWidth, givenWidth < context.plan.leastWideWidth(of: side) - 0.5 else {
            return side
        }
        return side.narrowed
    }

    /// Whether the side reaches the window's top under its title bar.
    private var reachesTop: Bool {
        !floatsBelowBar && context.plan.insets(of: shown).top == 0
    }

    /// Whether the side floats over the page below the top bar, which runs
    /// over its place while it is hidden.
    private var floatsBelowBar: Bool {
        guard let stagedPresentation, stagedPresentation.showsSidebar, !stagedPresentation.reservesSidebarWidth
        else { return false }
        return context.plan.floatingSidebarTop != nil
    }

    /// What the side leads with: a row the window's corner left with no
    /// pieces, as it holds what the row held, takes no room while the side
    /// floats below the top bar, which stands for it.
    private var head: [LayoutItem] {
        guard floatsBelowBar else { return shown.head }
        return shown.head.filter { BrowserLayoutPlan.row($0).map(BrowserLayoutPlan.holdsPieces) ?? true }
    }

    /// Whether the side reaches the window's top and starts with no row of
    /// buttons there, or is a rail, so it leaves that row's band empty.
    private var clearsTitleBar: Bool {
        reachesTop && (shown.isRail || !shown.startsWithRow)
    }

    /// What stands down the side, in order, each by its identity and
    /// whether it keeps the room round itself, as a row's band and the
    /// Space's pages do.
    private var blocks: [(id: UUID, isBand: Bool)] {
        let head = lines(of: head).map { ($0.id, isBand($0)) }
        let space = shown.spacePieces.isEmpty ? [] : [(Self.spaceBlock, holdsPager && shown.mountsPager)]
        return head + space + lines(of: shown.foot).map { ($0.id, isBand($0)) }
    }

    /// The columns the side stands on at the width it is given.
    private var grid: BrowserLayoutGrid {
        BrowserLayoutGrid(width: givenWidth ?? CGFloat(side.region.extent))
    }

    /// The Space's own pieces' place among the side's blocks.
    private static let spaceBlock = UUID()

    // MARK: - Actions - Presentation

    var body: some View {
        // Everything down a side stands on the grid: a row's band keeps the
        // room round its cells itself, and every other piece stands the
        // side's gap from what it meets. The side shares its height as the
        // layout editor does, so nothing leaves the window while anything
        // can still give way.
        let blocks = blocks
        let gap = BrowserLayoutPlan.blockGap
        let grid = grid
        BrowserLayoutColumnFit(core: model.browser.core) {
            ForEach(lines(of: head)) { line in
                lineView(
                    line, grid: grid,
                    isTitleRow: reachesTop && line.id == head.first.map(BrowserLayoutPlan.identity),
                    blendsInk: true
                )
                .padding(.top, Self.gap(before: line.id, in: blocks))
            }
            .zIndex(1)
            spacePieces(
                gap: Self.gap(before: Self.spaceBlock, in: blocks), grid: grid,
                followsBand: spaceFollowsBand(in: blocks))
            ForEach(lines(of: shown.foot)) { line in
                lineView(line, grid: grid, isTitleRow: false, blendsInk: true)
                    .padding(.top, Self.gap(before: line.id, in: blocks))
            }
            .layoutValue(key: BrowserLayoutColumnFit.StandsInFoot.self, value: true)
        }
        // A side under the window's title bar that doesn't start with a row
        // of buttons leaves that row's band empty, so the window moves by it.
        .padding(.top, clearsTitleBar ? BrowserLayoutPlan.rowHeight : blocks.first?.isBand == true ? 0 : gap)
        .padding(.bottom, blocks.last?.isBand == true ? 0 : gap)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        // The room between its pieces moves the window, at any size.
        .background { BrowserLayoutChromeSurface(isInEditor: context.isInEditor) }
        // Drawn as a rail for want of room, the side leads the Spaces' slide
        // with a pager that draws nothing.
        .background {
            if holdsPager, side.mountsPager, !shown.mountsPager {
                BrowserLayoutSpaceLead(context: context.sidebar)
            }
        }
        .onGeometryChange(for: CGFloat.self) {
            $0.size.width
        } action: {
            givenWidth = $0
        }
        .modifier(SpacePagerColorScheme(spaces: context.sidebar.availableSpaces, shown: model.browser.shownSpace))
        // The side holding the Space's open tabs is where the window's
        // sidebar list stands, whose narrow rows float their parts inward.
        .onChange(of: shown.holdsOpenTabs && !context.isInEditor ? side.region.edge : nil, initial: true) { _, edge in
            guard let edge else { return }
            model.sidebarInteraction.sidebarReorderState.register(holder: nil, edge: edge)
        }
        .environment(\.spacePagerPresentation, spacePagerPresentation)
        .environment(\.spaceSidebarBands, sidebarBands)
        // Its rows stand on the columns its width holds.
        .environment(\.browserLayoutGrid, grid)
        .environment(\.browserLayoutEdge, side.region.edge)
        .environment(\.browserLayoutIsRail, side.isRail)
        .environment(
            \.browserLayoutSpaceParts,
            BrowserLayoutSpaceParts(side: shown, context: context, followsBand: spaceFollowsBand(in: blocks))
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(shown.region.edge.title))
    }

    /// `items` down the side in lines: each a line of its own down a rail,
    /// and down a wide side, those narrower than it side by side.
    private func lines(of items: [LayoutItem]) -> [BrowserLayoutPlan.Line] {
        BrowserLayoutPlan.lines(
            of: items, columns: shown.isRail ? 1 : grid.count, inRail: shown.isRail, core: model.browser.core)
    }

    /// A line down the side: an item across the side's width, or those
    /// that stand side by side over their columns, sharing what the side
    /// has left by their weight where one grows. A line around the Space's
    /// own pieces `blendsInk`: its text and symbols take each Space's ink as
    /// a swipe moves between them. The Space's own pieces wear their Space's.
    @ViewBuilder private func lineView(
        _ line: BrowserLayoutPlan.Line, grid: BrowserLayoutGrid, isTitleRow: Bool, blendsInk: Bool = false
    ) -> some View {
        Group {
            if shown.isRail || line.isWhole(of: grid.count) {
                BrowserLayoutSideItem(item: line.places[0].item, side: shown, isTitleRow: isTitleRow, context: context)
            } else {
                BrowserLayoutLineFit(line: line, grid: grid) {
                    ForEach(line.places) { place in
                        BrowserLayoutSideItem(item: place.item, side: shown, isTitleRow: false, context: context)
                    }
                }
            }
        }
        .modifier(BrowserLayoutSpaceInk(context: context, isOn: blendsInk))
        .layoutValue(
            key: BrowserLayoutColumnFit.Weight.self, value: line.weight)
    }

    /// The Space's own pieces, `gap` below what stands above them: the
    /// pager, or each piece a block of the side's own.
    @ViewBuilder private func spacePieces(gap: CGFloat, grid: BrowserLayoutGrid, followsBand: Bool) -> some View {
        if shown.spacePieces.isEmpty {
            Spacer(minLength: 0)
        } else if holdsPager, shown.mountsPager {
            BrowserSidebarSpacePager(context: context.sidebar, pagesKey: pagesKey) { space, isSelected in
                BrowserSidebarSpacePage(
                    space: space,
                    isSelected: isSelected,
                    context: context.sidebar,
                    pages: model.pages,
                    openNewTab: model.openNewTab,
                    commandSurfaceNamespace: context.commandSurfaceNamespace,
                    tabPromotionNamespace: tabPromotionNamespace
                )
                .padding(.top, BrowserTabSelectionGlow.outset)
                .coordinateSpace(.named(SpaceSidebarBands.page))
                // Each page stands in a hosting view of its own, which keeps
                // what it inherited when it was made: the side's parts and
                // columns go with every root, so a layout that changes them
                // changes the pages too.
                .environment(\.browserLayoutGrid, grid)
                .environment(\.browserLayoutEdge, side.region.edge)
                .environment(\.browserLayoutIsRail, side.isRail)
                .environment(
                    \.browserLayoutSpaceParts,
                    BrowserLayoutSpaceParts(side: shown, context: context, followsBand: followsBand)
                )
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // The pager glides its pages into a new layout itself, from the
            // frame that first shows it, so SwiftUI moves its frame at once.
            .transaction { $0.animation = nil }
            .environment(\.spacePagerAddressBand, SpacePagerAddressBand(height: 0, spring: nil))
            .clipped()
            .padding(.top, -BrowserTabSelectionGlow.outset)
            .padding(.top, gap)
            .layoutValue(
                key: BrowserLayoutColumnFit.Weight.self, value: lines(of: shown.spaceItems).map(\.weight).max() ?? 1)
        } else {
            ForEach(lines(of: shown.spaceItems)) { line in
                lineView(line, grid: grid, isTitleRow: false)
                    .padding(
                        .top,
                        line.id == shown.spaceItems.first.map(BrowserLayoutPlan.identity)
                            ? gap : BrowserLayoutPlan.blockGap)
            }
        }
    }

    /// What every page draws beyond its own Space: the side's Space pieces
    /// and the layout the window stands in. As it changes, every page, those
    /// beside the shown one too, takes a new root, so a swipe never slides in
    /// pages of an old layout.
    private var pagesKey: Int {
        var key = Hasher()
        key.combine(shown.spaceItems.map(BrowserLayoutPlan.identity))
        key.combine(arrangement?.layout?.revision)
        return key.finalize()
    }

    /// Whether the Space's pages stand right under a row's band, or the
    /// title bar's band a side leaves empty, which keeps the room above
    /// them itself.
    private func spaceFollowsBand(in blocks: [(id: UUID, isBand: Bool)]) -> Bool {
        guard let index = blocks.firstIndex(where: { $0.id == Self.spaceBlock }) else { return false }
        return index > 0 ? blocks[index - 1].isBand : clearsTitleBar
    }

    /// Whether `line` is a row's band across the side.
    private func isBand(_ line: BrowserLayoutPlan.Line) -> Bool {
        !shown.isRail && BrowserLayoutPlan.row(line.places[0].item) != nil
    }

    /// The room above the block `id`: the side's gap between two pieces,
    /// none beside a band.
    private static func gap(before id: UUID, in blocks: [(id: UUID, isBand: Bool)]) -> CGFloat {
        guard let index = blocks.firstIndex(where: { $0.id == id }), index > 0 else { return 0 }
        return blocks[index].isBand || blocks[index - 1].isBand ? 0 : BrowserLayoutPlan.blockGap
    }
}

/// The ink of the Space a side shows over a line of its own pieces, blended
/// between two Spaces as a swipe moves between them, while `isOn`.
private struct BrowserLayoutSpaceInk: ViewModifier {
    // MARK: - Variables

    let context: BrowserLayoutPieceContext
    let isOn: Bool

    // MARK: - Actions - Drawing

    func body(content: Content) -> some View {
        if isOn {
            content.modifier(
                SpaceForegroundBlend(
                    spaces: context.sidebar.availableSpaces, selectedSpaceID: context.model.browser.selectedSpaceID))
        } else {
            content
        }
    }
}

/// One item down a side: a piece as wide as the side, or a button row across
/// it, which in a rail stands its buttons one above the other.
struct BrowserLayoutSideItem: View {
    // MARK: - Variables

    let item: LayoutItem
    let side: BrowserLayoutPlan.Side
    /// Whether the item is the side's first row along the window's top,
    /// whose cells stand on the line of the window's buttons.
    let isTitleRow: Bool
    let context: BrowserLayoutPieceContext

    // MARK: - Actions - Presentation

    var body: some View {
        if let row = BrowserLayoutPlan.row(item) {
            rowView(row)
        } else if let piece = BrowserLayoutPlan.piece(item) {
            // The piece stands as tall as its component sizes it.
            BrowserLayoutPieceView(piece: piece, form: side.isRail ? .rail : .column, context: context)
                .padding(.horizontal, side.isRail ? 0 : BrowserLayoutPlan.sideInset)
                .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder private func rowView(_ row: LayoutRow) -> some View {
        if side.isRail {
            VStack(spacing: BrowserLayoutPlan.gutter) {
                ForEach(BrowserLayoutPlan.pieces(in: .layoutRow(row))) { piece in
                    BrowserLayoutPieceView(piece: piece, form: .rail, context: context)
                }
            }
            .frame(maxWidth: .infinity)
        } else {
            BrowserLayoutRow(row: row, form: .row, context: context)
                .frame(height: BrowserLayoutPlan.fieldHeight)
                // Along the window's top, on the line of its buttons.
                .modifier(BrowserLayoutTitleLine(isOn: isTitleRow, band: BrowserLayoutPlan.rowHeight))
                .padding(.horizontal, BrowserLayoutGrid.inset)
                .frame(height: BrowserLayoutPlan.rowHeight)
                // The room round the row moves the window as the row does.
                .background { BrowserLayoutChromeSurface(isInEditor: context.isInEditor) }
        }
    }
}

/// A row of pieces across a bar or a side, each as wide as its units or its
/// control, the ones that grow sharing what is left.
struct BrowserLayoutRow: View {
    // MARK: - Variables

    let row: LayoutRow
    let form: BrowserLayoutPieceForm
    let context: BrowserLayoutPieceContext

    /// The pieces the row folded away, which its overflow button offers.
    @State private var folded: Set<UUID> = []
    @Environment(\.browserLayoutGrid) private var grid
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let space = "browser-layout-row"

    // MARK: - Actions - Presentation

    var body: some View {
        let pieces = BrowserLayoutPlan.pieces(in: .layoutRow(row))
        BrowserLayoutRowFit(
            row: row, spacing: grid.gap, folds: !context.isInEditor, core: context.model.browser.core
        ) {
            ForEach(pieces) { piece in
                BrowserLayoutPieceView(piece: piece, form: form, context: context)
                    .accessibilityHidden(folded.contains(piece.id))
                    .onGeometryChange(for: Bool.self) { proxy in
                        proxy.frame(in: .named(Self.space)).minX > BrowserLayoutRowFit.foldedOffset / 2
                    } action: { isFolded in
                        if isFolded { folded.insert(piece.id) } else { folded.remove(piece.id) }
                    }
                    // The row reads it only from each piece's outermost
                    // modifiers.
                    .layoutValue(key: BrowserLayoutRowFit.PieceID.self, value: piece.id)
            }
            BrowserLayoutRowOverflow(folded: pieces.filter { folded.contains($0.id) }, context: context)
                .layoutValue(key: BrowserLayoutRowFit.IsOverflow.self, value: true)
        }
        .coordinateSpace(.named(Self.space))
        .frame(maxHeight: .infinity)
        // A row nothing in it grows across leaves the room past its pieces
        // free to move the window.
        .background {
            if !growsAcross {
                BrowserLayoutChromeSurface(isInEditor: context.isInEditor)
                    .accessibilityHidden(true)
            }
        }
        // Pins make room as a tab is picked up and give it back as it is
        // let go, the row's other pieces moving with them.
        .animation(CrestMotion.dragSource.unlessReducingMotion(reduceMotion), value: makesRoomForPins)
        // The editor folds nothing, and its pieces' badges reach past the row.
        .clipShape(Rectangle().inset(by: context.isInEditor ? -60 : 0))
    }

    private var growsAcross: Bool {
        BrowserLayoutPlan.pieces(in: .layoutRow(row)).contains { $0.grows || $0.kind.role.isEmptyRoom }
    }

    /// Whether the row's pins make room for a carried tab.
    private var makesRoomForPins: Bool {
        context.model.sidebarInteraction.carriesTab
            && BrowserLayoutPlan.pieces(in: .layoutRow(row)).contains(where: \.kind.role.standsAsPins)
    }
}

/// The bars of a customized layout along the page's top and bottom, between
/// the sides, laid over the page's column.
struct BrowserLayoutBarsLayer: View {
    // MARK: - Types

    /// How wide the sides stand at the window's leading and trailing ends.
    struct Ends: Equatable {
        static let none = Ends(leadingSide: 0, trailingSide: 0, leadingCorner: 0, trailingCorner: 0)

        /// How far the page stands in from each end, which a bar that runs
        /// only over the page leaves free where the other bar reaches over
        /// the side.
        let leadingSide: CGFloat
        let trailingSide: CGFloat
        /// How wide a corner of its own is at each end: its side's width,
        /// whether or not the side shows.
        let leadingCorner: CGFloat
        let trailingCorner: CGFloat
    }

    // MARK: - Variables

    let plan: BrowserLayoutPlan
    let context: BrowserLayoutPieceContext
    var ends = Ends.none
    /// The sidebar's columns, which the bars carry across the page.
    var grid = BrowserLayoutGrid.standard

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The edges of the bars that hide until pointed at that the pointer is
    /// reaching for: on the strip along one, or out of the window past it.
    @State private var reachedEdges: Set<LayoutEdge> = []

    // MARK: - Actions - Presentation

    var body: some View {
        VStack(spacing: 0) {
            if let top = plan.top {
                bar(top)
            }
            Spacer(minLength: 0)
                .allowsHitTesting(false)
            if let bottom = plan.bottom {
                bar(bottom)
            }
        }
        // AppKit watches the pointer reach for a hiding bar's edge across
        // the whole page, where the page itself and the window's resize
        // border would keep a hover of SwiftUI's from it.
        .background {
            ZStack {
                if let top = plan.top, top.hides { reachTracker(along: top.region.edge, edge: .top) }
                if let bottom = plan.bottom, bottom.hides { reachTracker(along: bottom.region.edge, edge: .bottom) }
            }
        }
        .modifier(
            SpacePagerColorScheme(spaces: context.sidebar.availableSpaces, shown: context.model.browser.shownSpace)
        )
        .modifier(
            SpaceForegroundBlend(
                spaces: context.sidebar.availableSpaces, selectedSpaceID: context.model.browser.selectedSpaceID)
        )
        .environment(\.guardsTitleBarInput, true)
        .environment(\.browserLayoutGrid, grid)
    }

    private func bar(_ bar: BrowserLayoutPlan.Bar) -> some View {
        HStack(spacing: 0) {
            gap(of: bar, at: .leading)
            band(bar)
            gap(of: bar, at: .trailing)
        }
        .overlay(alignment: .topLeading) {
            if !bar.lead.isEmpty {
                BrowserLayoutBarLead(bar: bar, context: context)
            }
        }
        // The room left over a side would otherwise take every height
        // offered, and the bar would stand in the middle of the window.
        .frame(height: bar.height)
        .environment(\.browserLayoutEdge, bar.region.edge)
    }

    /// The bar with the corners of their own at its ends, on one surface.
    /// One that goes with the sidebar, or for the page only, slides off
    /// its edge as the page takes its room, and back.
    private func band(_ bar: BrowserLayoutPlan.Bar) -> some View {
        ZStack {
            if bar.hides {
                BrowserLayoutHidingBar(
                    bar: bar, context: context, isReachedFor: reachedEdges.contains(bar.region.edge))
            } else {
                HStack(spacing: 0) {
                    corner(of: bar, at: .leading)
                    BrowserLayoutBarView(bar: bar, context: context)
                    corner(of: bar, at: .trailing)
                }
                .frame(height: bar.height)
                .background { BrowserWindowTitleBarSurface() }
                .transition(.move(edge: bar.region.edge == .top ? .top : .bottom).combined(with: .opacity))
            }
        }
        .animation(CrestMotion.chrome.unlessReducingMotion(reduceMotion), value: bar.hides)
    }

    /// Watches for the pointer reaching for the window's edge along
    /// `layoutEdge`, `edge` in SwiftUI's terms, where a bar hides.
    private func reachTracker(along layoutEdge: LayoutEdge, edge: Edge) -> some View {
        BrowserEdgeRevealTracker(strip: BrowserLayoutPlan.revealStrip, edge: edge) { reached in
            if reached {
                reachedEdges.insert(layoutEdge)
            } else {
                reachedEdges.remove(layoutEdge)
            }
        }
    }

    /// The room over the side at `end` that a bar running only over the
    /// page leaves free, where the other bar reaches over that side or the
    /// window's corner holds pieces at the top bar's start, which the top
    /// bar's own pieces stand past.
    @ViewBuilder private func gap(of bar: BrowserLayoutPlan.Bar, at end: HorizontalEdge) -> some View {
        if plan.barsReach(toward: end), plan.reach(of: bar, toward: end) == nil {
            if end == .leading {
                let lead = bar.lead.isEmpty ? 0 : plan.topLeadWidth(on: grid) - BrowserLayoutGrid.inset
                BrowserLayoutBarLeadingRoom(standing: max(ends.leadingSide, lead), pastLead: !bar.lead.isEmpty)
            } else {
                Color.clear
                    .frame(width: ends.trailingSide)
                    .allowsHitTesting(false)
            }
        }
    }

    @ViewBuilder private func corner(of bar: BrowserLayoutPlan.Bar, at end: HorizontalEdge) -> some View {
        if let corner = plan.reach(of: bar, toward: end), corner.owner.holdsPieces {
            BrowserLayoutCornerView(corner: corner, bar: bar, context: context)
                .frame(width: end == .leading ? ends.leadingCorner : ends.trailingCorner)
        }
    }
}

/// The room over the side at a bar's leading end that the bar leaves free:
/// as far in as the window's stage has the page now, or the top bar's own
/// pieces past the corner's, frame by frame as it moves the page.
struct BrowserLayoutBarLeadingRoom: View {
    // MARK: - Variables

    /// The room where no stage moves the page.
    let standing: CGFloat
    /// Whether the bar's own pieces stand past pieces the window's corner
    /// holds at its start.
    let pastLead: Bool

    @Environment(\.browserShellStageBarRoom) private var room
    /// The room to the page and to the top bar's own pieces as the stage
    /// last moved them.
    @State private var moved: (page: CGFloat, top: CGFloat)?

    // MARK: - Actions - Presentation

    var body: some View {
        Color.clear
            .frame(width: (moved ?? room.map { ($0.page, $0.top) }).map { pastLead ? $0.top : $0.page } ?? standing)
            .allowsHitTesting(false)
            .onReceive(room?.changes.eraseToAnyPublisher() ?? Empty().eraseToAnyPublisher()) { _ in
                moved = room.map { ($0.page, $0.top) }
            }
    }
}

/// The pieces the window's corner holds at a bar's start, level with its
/// first row, which stand there whether or not the sidebar they come from
/// shows.
struct BrowserLayoutBarLead: View {
    // MARK: - Variables

    let bar: BrowserLayoutPlan.Bar
    let context: BrowserLayoutPieceContext

    @Environment(\.browserLayoutGrid) private var grid

    // MARK: - Actions - Presentation

    var body: some View {
        HStack(spacing: grid.gap) {
            ForEach(bar.lead) { piece in
                BrowserLayoutPieceView(piece: piece, form: .bar, context: context)
            }
        }
        .frame(height: BrowserLayoutPlan.fieldHeight)
        .modifier(BrowserLayoutTitleLine(isOn: bar.region.edge == .top, band: BrowserLayoutPlan.titleBarHeight))
        .padding(.leading, BrowserLayoutGrid.inset)
        .padding(.trailing, grid.gap)
        .padding(.vertical, BrowserLayoutPlan.barRowInset)
        .frame(height: BrowserLayoutPlan.barHeight(rows: 1))
        // The room round the pieces moves the window as the bar's does.
        .background { BrowserWindowTitleBarSurface() }
    }
}

/// A corner of its own: its pieces in a row, level with its bar's row
/// nearest the window's edge.
struct BrowserLayoutCornerView: View {
    // MARK: - Variables

    let corner: LayoutCornerRegion
    let bar: BrowserLayoutPlan.Bar
    let context: BrowserLayoutPieceContext

    // MARK: - Actions - Presentation

    var body: some View {
        let isTop = corner.corner.bar == .top
        BrowserLayoutRow(row: BrowserLayoutPlan.row(of: corner), form: .bar, context: context)
            .frame(height: BrowserLayoutPlan.fieldHeight)
            .modifier(BrowserLayoutTitleLine(isOn: isTop, band: BrowserLayoutPlan.titleBarHeight))
            .padding(.horizontal, BrowserLayoutGrid.inset)
            .padding(.vertical, BrowserLayoutPlan.barRowInset)
            .frame(maxHeight: .infinity, alignment: isTop ? .top : .bottom)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(corner.owner.title))
    }
}

/// A bar's rows, one above the other.
struct BrowserLayoutBarView: View {
    // MARK: - Variables

    let bar: BrowserLayoutPlan.Bar
    let context: BrowserLayoutPieceContext

    @Environment(\.browserLayoutGrid) private var grid

    // MARK: - Actions - Presentation

    var body: some View {
        let split = bar.split(bar.lines)
        HStack(spacing: grid.gap) {
            spanning(split.leading)
            VStack(spacing: BrowserLayoutPlan.rowGap) {
                ForEach(split.rows) { row in
                    BrowserLayoutRow(row: row, form: .bar, context: context)
                        .frame(height: BrowserLayoutPlan.fieldHeight)
                }
            }
            spanning(split.trailing)
        }
        .modifier(BrowserLayoutTitleLine(isOn: bar.region.edge == .top, band: BrowserLayoutPlan.titleBarHeight))
        .padding(.horizontal, BrowserLayoutGrid.inset)
        .padding(.vertical, BrowserLayoutPlan.barRowInset)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(bar.region.edge.title))
    }

    /// The pieces that stand beside the rows, taking both.
    private func spanning(_ pieces: [LayoutPiece]) -> some View {
        ForEach(pieces) { piece in
            BrowserLayoutPieceView(piece: piece, form: .bar, context: context)
                .environment(\.browserLayoutSpansRows, true)
        }
    }
}

/// Moves rows along the window's top onto the line of the window's own
/// buttons, as today's title strip does, their band staying where it is.
struct BrowserLayoutTitleLine: ViewModifier {
    let isOn: Bool
    /// How tall the band the rows are centred in stands.
    let band: CGFloat

    @Environment(\.browserWindowControlsCenterY) private var windowControlsCenterY

    func body(content: Content) -> some View {
        content.offset(y: isOn ? (windowControlsCenterY ?? band / 2) - band / 2 : 0)
    }
}

/// What a customized side shows in the Space's page, in order: the Space's
/// own pieces and whatever stands among them. Nil keeps today's sidebar.
struct BrowserLayoutSpaceParts {
    // MARK: - Variables

    /// The Space's own pieces and what stands among them.
    let items: [LayoutItem]
    /// The side the items stand in, which draws what stands among the
    /// Space's own pieces.
    let side: BrowserLayoutPlan.Side?
    /// What the items among the Space's pieces draw from.
    let context: BrowserLayoutPieceContext
    /// Whether the page is the layout editor's picture of a piece, which
    /// takes no input of its own.
    let isPicture: Bool
    /// Whether the page stands right under a row's band, which keeps the
    /// room above the pinned tabs itself.
    let followsBand: Bool

    // MARK: - Initializers

    /// The parts of `side`, or only `items` of it, as the editor pictures
    /// one piece.
    @MainActor init(side: BrowserLayoutPlan.Side, context: BrowserLayoutPieceContext, followsBand: Bool) {
        self.side = side
        self.context = context
        self.followsBand = followsBand
        items = side.spaceItems
        isPicture = false
    }

    /// The parts of `piece` alone, in the window or, as `isPicture` says,
    /// in the editor's picture of it.
    init(alone piece: LayoutPiece, context: BrowserLayoutPieceContext, isPicture: Bool) {
        side = nil
        self.context = context
        items = [.layoutPiece(piece)]
        self.isPicture = isPicture
        followsBand = false
    }

    // MARK: - Actions - Reading

    @MainActor func shows(_ kind: LayoutPieceKind) -> Bool {
        items.contains { spacePiece($0)?.kind == kind }
    }

    /// Whether the side's own address field turns into the Library's search
    /// while the Library is open there, so the Library brings none of its
    /// own: where the field stands in the same wide side.
    @MainActor var fieldSearches: Bool {
        guard let side, !side.isRail else { return false }
        return side.region.items.contains { item in
            BrowserLayoutPlan.pieces(in: item).contains { $0.kind == .addressField }
        }
    }

    /// The Space's own piece `item` is, or nil for anything else.
    @MainActor func spacePiece(_ item: LayoutItem) -> LayoutPiece? {
        BrowserLayoutPlan.piece(item).flatMap { $0.kind.isPerSpace ? $0 : nil }
    }

    /// Whether anything of the parts grows down the side into what it has
    /// left.
    @MainActor var growsDown: Bool {
        items.compactMap(BrowserLayoutPlan.piece).contains(where: BrowserLayoutPlan.growsDownSide)
    }

    /// The items in lines across a side `columns` columns wide; each a line
    /// of its own where they picture one piece alone.
    @MainActor func lines(columns: Int) -> [BrowserLayoutPlan.Line] {
        guard side != nil else {
            return BrowserLayoutPlan.placed(items).map {
                BrowserLayoutPlan.Line(places: [.init(item: $0.item, id: $0.id, first: 0, columns: columns)])
            }
        }
        return BrowserLayoutPlan.lines(
            of: items, columns: columns, inRail: side?.isRail ?? false, core: context.model.browser.core)
    }
}

/// Something a layout places among the Space's own pieces, in the Space's
/// page: itself on the page the window shows, and a still picture of itself
/// on a page beside it, which a swipe brings in.
struct BrowserLayoutSpaceItem: View {
    // MARK: - Variables

    let item: LayoutItem
    let parts: BrowserLayoutSpaceParts
    let isShown: Bool

    // MARK: - Actions - Presentation

    var body: some View {
        if let side = parts.side {
            BrowserLayoutSideItem(
                item: item, side: side, isTitleRow: false, context: isShown ? parts.context : parts.context.lifted
            )
            .allowsHitTesting(isShown && !parts.isPicture)
        }
    }
}

extension EnvironmentValues {
    @Entry var browserLayoutSpaceParts: BrowserLayoutSpaceParts?
    /// Whether what draws here is the layout editor's picture of a piece,
    /// which stands for it and answers no pointer.
    @Entry var browserLayoutIsPicture = false
    /// The piece the layout editor carries, which a field it was carried out
    /// of or into leaves a gap for.
    @Entry var browserLayoutCarriedPiece: UUID?
}

/// Gives a region of a customized layout what its pieces draw from, and
/// draws the Library's flyout out of the Library button wherever the region
/// holds it.
struct BrowserLayoutRegionContent<Content: View>: View {
    // MARK: - Variables

    let model: BrowserRootModel
    let context: BrowserSidebarContext
    let plan: BrowserLayoutPlan
    let windowControls: BrowserWindowControlsAnchor
    let commandSurfaceNamespace: Namespace.ID
    /// Hears when something of the region's comes out over the page, or goes.
    var flyoutChanged: ((Bool) -> Void)? = nil
    @ViewBuilder let content: (BrowserLayoutPieceContext) -> Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var libraryFlyout = BrowserSidebarLibraryFlyoutPresentation()
    @State private var spaceSelector = BrowserLayoutPlatePresentation()
    @State private var extensionsList = BrowserLayoutPlatePresentation()

    /// Whether the layout editor is open over the window.
    private var isUnderEditor: Bool { model.chrome.layoutEditor != nil }

    /// Whether something of the region's stands out over the page: the
    /// Library's flyout, the Space Selector's list or the Extensions list.
    private var showsFlyout: Bool {
        libraryFlyout.isShown || spaceSelector.phase.isListed || extensionsList.phase.isListed
    }

    // MARK: - Actions - Presentation

    /// What the region's pieces draw from.
    private var pieceContext: BrowserLayoutPieceContext {
        BrowserLayoutPieceContext(
            model: model, sidebar: context, plan: plan, windowControls: windowControls,
            commandSurfaceNamespace: commandSurfaceNamespace, libraryFlyout: libraryFlyout,
            spaceSelector: spaceSelector, extensionsList: extensionsList)
    }

    var body: some View {
        content(pieceContext)
            .overlayPreferenceValue(BrowserSidebarLibraryFlyout.CornerAnchor.self) { corner in
                // The layout editor draws the window's chrome for itself, the
                // Library's corner included, over this one.
                if let corner, !isUnderEditor {
                    GeometryReader { proxy in
                        BrowserSidebarLibraryCornerLayer(
                            context: context, corner: proxy[corner.bounds], opening: corner.opening,
                            space: proxy.size, standsAtLeadingEdge: proxy.frame(in: .global).minX < proxy.size.width,
                            presentation: libraryFlyout)
                    }
                }
            }
            .overlay {
                // The Space Selector's list grows out of its control over the
                // region, and the Library's pile.
                if spaceSelector.phase.isListed, !isUnderEditor {
                    GeometryReader { proxy in
                        let region = proxy.frame(in: .global)
                        BrowserLayoutSpaceSelectorList(
                            browser: model.browser, presentation: spaceSelector,
                            control: spaceSelector.controlFrame.offsetBy(dx: -region.minX, dy: -region.minY),
                            form: spaceSelector.form, space: proxy.size, region: region,
                            standsAtLeadingEdge: region.minX < proxy.size.width, selectSpace: context.selectSpace)
                    }
                }
            }
            .overlay {
                // The Extensions list grows out of its button over the region,
                // and the Library's pile.
                if extensionsList.phase.isListed, !isUnderEditor {
                    GeometryReader { proxy in
                        let region = proxy.frame(in: .global)
                        BrowserLayoutExtensionsList(
                            context: pieceContext, presentation: extensionsList,
                            control: extensionsList.controlFrame.offsetBy(dx: -region.minX, dy: -region.minY),
                            form: extensionsList.form, space: proxy.size, region: region,
                            standsAtLeadingEdge: region.minX < proxy.size.width)
                    }
                }
            }
            .animation(CrestMotion.utilityFanReveal.unlessReducingMotion(reduceMotion), value: libraryFlyout.isShown)
            .onChange(of: context.utilityPresentation.surface != nil) { _, isOpen in
                if isOpen { libraryFlyout.dismiss() }
            }
            .onChange(of: isUnderEditor) { _, isUnder in
                if isUnder {
                    libraryFlyout.dismiss()
                    spaceSelector.dismiss()
                    extensionsList.dismiss()
                }
            }
            .onChange(of: showsFlyout) { _, isShown in flyoutChanged?(isShown) }
            .onDisappear { if showsFlyout { flyoutChanged?(false) } }
    }
}
