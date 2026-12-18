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
        context.plan.insets(of: shown).top == 0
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
        let head = BrowserLayoutPlan.runs(shown.head).map { ($0.id, isBand($0)) }
        let space = shown.spacePieces.isEmpty ? [] : [(Self.spaceBlock, holdsPager && shown.mountsPager)]
        return head + space + BrowserLayoutPlan.runs(shown.foot).map { ($0.id, isBand($0)) }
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
        BrowserLayoutColumnFit {
            ForEach(BrowserLayoutPlan.runs(shown.head)) { run in
                BrowserLayoutSideRun(
                    run: run, side: shown,
                    isTitleRow: reachesTop && run.id == shown.head.first.map(BrowserLayoutPlan.identity),
                    context: context
                )
                .padding(.top, Self.gap(before: run.id, in: blocks))
            }
            .zIndex(1)
            spacePieces(gap: Self.gap(before: Self.spaceBlock, in: blocks))
            ForEach(BrowserLayoutPlan.runs(shown.foot)) { run in
                BrowserLayoutSideRun(run: run, side: shown, isTitleRow: false, context: context)
                    .padding(.top, Self.gap(before: run.id, in: blocks))
            }
            .layoutValue(key: BrowserLayoutColumnFit.StandsInFoot.self, value: true)
        }
        // A side under the window's title bar that doesn't start with a row
        // of buttons leaves that row's band empty, so the window moves by it.
        .padding(.top, clearsTitleBar ? BrowserLayoutPlan.rowHeight : blocks.first?.isBand == true ? 0 : gap)
        .padding(.bottom, blocks.last?.isBand == true ? 0 : gap)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onGeometryChange(for: CGFloat.self) {
            $0.size.width
        } action: {
            givenWidth = $0
        }
        .modifier(SpacePagerColorScheme(spaces: context.sidebar.availableSpaces, shown: model.browser.shownSpace))
        .modifier(
            SpaceForegroundBlend(
                spaces: context.sidebar.availableSpaces, selectedSpaceID: model.browser.selectedSpaceID)
        )
        .environment(\.spacePagerPresentation, spacePagerPresentation)
        .environment(\.spaceSidebarBands, sidebarBands)
        // Its rows stand on the columns its width holds.
        .environment(\.browserLayoutGrid, BrowserLayoutGrid(width: givenWidth ?? CGFloat(side.region.extent)))
        .environment(
            \.browserLayoutSpaceParts,
            BrowserLayoutSpaceParts(side: shown, context: context, followsBand: spaceFollowsBand(in: blocks))
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(shown.region.edge.title))
    }

    /// The Space's own pieces, `gap` below what stands above them: the
    /// pager, or each piece a block of the side's own.
    @ViewBuilder private func spacePieces(gap: CGFloat) -> some View {
        if shown.spacePieces.isEmpty {
            Spacer(minLength: 0)
        } else if holdsPager, shown.mountsPager {
            BrowserSidebarSpacePager(context: context.sidebar) { space, isSelected in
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
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .environment(\.spacePagerAddressBand, SpacePagerAddressBand(height: 0, spring: nil))
            .clipped()
            .padding(.top, -BrowserTabSelectionGlow.outset)
            .padding(.top, gap)
        } else {
            ForEach(BrowserLayoutPlan.placed(shown.spaceItems)) { placed in
                BrowserLayoutSideItem(item: placed.item, side: shown, isTitleRow: false, context: context)
                    .padding(
                        .top,
                        placed.id == shown.spaceItems.first.map(BrowserLayoutPlan.identity)
                            ? gap : BrowserLayoutPlan.blockGap)
            }
        }
    }

    /// Whether the Space's pages stand right under a row's band, or the
    /// title bar's band a side leaves empty, which keeps the room above
    /// them itself.
    private func spaceFollowsBand(in blocks: [(id: UUID, isBand: Bool)]) -> Bool {
        guard let index = blocks.firstIndex(where: { $0.id == Self.spaceBlock }) else { return false }
        return index > 0 ? blocks[index - 1].isBand : clearsTitleBar
    }

    /// Whether `run` is a row's band across the side.
    private func isBand(_ run: BrowserLayoutPlan.Run) -> Bool {
        !shown.isRail && !run.isStack && run.items.first.flatMap(BrowserLayoutPlan.row) != nil
    }

    /// The room above the block `id`: the side's gap between two pieces,
    /// none beside a band.
    private static func gap(before id: UUID, in blocks: [(id: UUID, isBand: Bool)]) -> CGFloat {
        guard let index = blocks.firstIndex(where: { $0.id == id }), index > 0 else { return 0 }
        return blocks[index].isBand || blocks[index - 1].isBand ? 0 : BrowserLayoutPlan.blockGap
    }
}

/// A run of a side's items: one item, or widgets standing together, which
/// share one card, the sidebar's widget deck, drawn once.
struct BrowserLayoutSideRun: View {
    // MARK: - Variables

    let run: BrowserLayoutPlan.Run
    let side: BrowserLayoutPlan.Side
    /// Whether the run is the side's first row along the window's top.
    let isTitleRow: Bool
    let context: BrowserLayoutPieceContext

    /// The card's corners, a plate's, as the card is the widgets' cells.
    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: BrowserLayoutPlan.plateRadius, style: .continuous)
    }

    // MARK: - Actions - Presentation

    var body: some View {
        if !run.isStack || side.isRail {
            ForEach(BrowserLayoutPlan.placed(run.items)) { placed in
                BrowserLayoutSideItem(item: placed.item, side: side, isTitleRow: isTitleRow, context: context)
            }
        } else if context.isInEditor {
            // Each widget a row of one card, as the deck shows them; the
            // card is as large as their cells.
            VStack(spacing: BrowserLayoutPlan.gutter) {
                ForEach(BrowserLayoutPlan.placed(run.items)) { placed in
                    BrowserLayoutSideItem(
                        item: placed.item, side: side, isTitleRow: false, context: context, isInset: false)
                }
            }
            .background {
                CrestSurfaceLayer(shape: shape)
                    .overlay { shape.strokeBorder(CrestBrandTheme.line, lineWidth: CrestLayout.hairline) }
            }
            .padding(.horizontal, BrowserLayoutPlan.sideInset)
        } else if let first = run.items.first {
            // The deck shows every widget that has something to show.
            BrowserLayoutSideItem(item: first, side: side, isTitleRow: false, context: context)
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
    /// Whether a piece down a wide side stands a side's inset in from its
    /// edges, as one not on a card it shares does.
    var isInset = true

    // MARK: - Actions - Presentation

    var body: some View {
        if let row = BrowserLayoutPlan.row(item) {
            rowView(row)
        } else if let piece = BrowserLayoutPlan.piece(item) {
            BrowserLayoutPieceView(piece: piece, form: side.isRail ? .rail : .column, context: context)
                .frame(maxHeight: piece.kind == .flexibleSpace ? .infinity : nil)
                .padding(.horizontal, isInset && !side.isRail ? BrowserLayoutPlan.sideInset : 0)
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
                .modifier(BrowserLayoutTitleLine(isOn: isTitleRow))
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

    private static let space = "browser-layout-row"

    // MARK: - Actions - Presentation

    var body: some View {
        let pieces = BrowserLayoutPlan.pieces(in: .layoutRow(row))
        BrowserLayoutRowFit(spacing: grid.gap, folds: !context.isInEditor) {
            ForEach(pieces) { piece in
                BrowserLayoutPieceView(piece: piece, form: form, context: context)
                    .accessibilityHidden(folded.contains(piece.id))
                    .onGeometryChange(for: Bool.self) { proxy in
                        proxy.frame(in: .named(Self.space)).minX > BrowserLayoutRowFit.foldedOffset / 2
                    } action: { isFolded in
                        if isFolded { folded.insert(piece.id) } else { folded.remove(piece.id) }
                    }
                    // The row reads these only from each piece's outermost
                    // modifiers.
                    .layoutValue(key: BrowserLayoutRowFit.FoldPriority.self, value: Int(piece.kind.foldPriority))
                    .layoutValue(key: BrowserLayoutRowFit.KeepsInView.self, value: context.plan.keepsInView(piece))
                    .layoutValue(
                        key: BrowserLayoutRowFit.FoldsIntoMenu.self, value: BrowserLayoutRowOverflow.offers(piece.kind)
                    )
                    .layoutValue(key: BrowserLayoutRowFit.IsSpace.self, value: piece.kind == .flexibleSpace)
            }
            if !growsAcross {
                // A row nothing in it grows across leaves its end free to
                // move the window.
                Color.clear
                    .frame(maxWidth: .infinity)
                    .background { BrowserLayoutChromeSurface(isInEditor: context.isInEditor) }
                    .accessibilityHidden(true)
            }
            BrowserLayoutRowOverflow(folded: pieces.filter { folded.contains($0.id) }, context: context)
                .layoutValue(key: BrowserLayoutRowFit.IsOverflow.self, value: true)
        }
        .coordinateSpace(.named(Self.space))
        .frame(maxHeight: .infinity)
        // The editor folds nothing, and its pieces' badges reach past the row.
        .clipShape(Rectangle().inset(by: context.isInEditor ? -60 : 0))
    }

    private var growsAcross: Bool {
        BrowserLayoutPlan.pieces(in: .layoutRow(row)).contains { $0.grows || $0.kind == .flexibleSpace }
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
    }

    /// The bar with the corners of their own at its ends, on one surface.
    @ViewBuilder private func band(_ bar: BrowserLayoutPlan.Bar) -> some View {
        if bar.hides {
            BrowserLayoutHidingBar(bar: bar, context: context)
        } else {
            HStack(spacing: 0) {
                corner(of: bar, at: .leading)
                BrowserLayoutBarView(bar: bar, context: context)
                corner(of: bar, at: .trailing)
            }
            .frame(height: bar.height)
            .background { BrowserWindowTitleBarSurface() }
        }
    }

    /// The room over the side at `end` that a bar running only over the
    /// page leaves free, where the other bar reaches over that side.
    @ViewBuilder private func gap(of bar: BrowserLayoutPlan.Bar, at end: HorizontalEdge) -> some View {
        if plan.barsReach(toward: end), plan.reach(of: bar, toward: end) == nil {
            Color.clear
                .frame(width: end == .leading ? ends.leadingSide : ends.trailingSide)
                .allowsHitTesting(false)
        }
    }

    @ViewBuilder private func corner(of bar: BrowserLayoutPlan.Bar, at end: HorizontalEdge) -> some View {
        if let corner = plan.reach(of: bar, toward: end), corner.owner.holdsPieces {
            BrowserLayoutCornerView(corner: corner, bar: bar, context: context)
                .frame(width: end == .leading ? ends.leadingCorner : ends.trailingCorner)
        }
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
            .modifier(BrowserLayoutTitleLine(isOn: isTop))
            .padding(.horizontal, BrowserLayoutGrid.inset)
            .padding(.vertical, BrowserLayoutPlan.rowInset)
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

    // MARK: - Actions - Presentation

    var body: some View {
        VStack(spacing: BrowserLayoutPlan.rowGap) {
            ForEach(bar.rows) { row in
                BrowserLayoutRow(row: row, form: .bar, context: context)
                    .frame(height: BrowserLayoutPlan.fieldHeight)
            }
        }
        .modifier(BrowserLayoutTitleLine(isOn: bar.region.edge == .top))
        .padding(.horizontal, BrowserLayoutGrid.inset)
        .padding(.vertical, BrowserLayoutPlan.rowInset)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(bar.region.edge.title))
    }
}

/// Moves rows along the window's top onto the line of the window's own
/// buttons, as today's title strip does, their band staying where it is.
struct BrowserLayoutTitleLine: ViewModifier {
    let isOn: Bool

    @Environment(\.browserWindowControlsCenterY) private var windowControlsCenterY

    func body(content: Content) -> some View {
        content.offset(
            y: isOn ? (windowControlsCenterY ?? BrowserLayoutPlan.rowHeight / 2) - BrowserLayoutPlan.rowHeight / 2 : 0)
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
    init(side: BrowserLayoutPlan.Side, context: BrowserLayoutPieceContext, followsBand: Bool) {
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
        items.contains { spaceKind(of: $0) == kind }
    }

    /// The kind of the Space's own piece `item` is, or nil for anything else.
    @MainActor func spaceKind(of item: LayoutItem) -> LayoutPieceKind? {
        BrowserLayoutPlan.piece(item).flatMap { $0.kind.isPerSpace ? $0.kind : nil }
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
    /// Hears when the Library's flyout shows or goes.
    var flyoutChanged: ((Bool) -> Void)? = nil
    @ViewBuilder let content: (BrowserLayoutPieceContext) -> Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var libraryFlyout = BrowserSidebarLibraryFlyoutPresentation()

    /// Whether the layout editor is open over the window.
    private var isUnderEditor: Bool { model.chrome.layoutEditor != nil }

    // MARK: - Actions - Presentation

    var body: some View {
        content(
            BrowserLayoutPieceContext(
                model: model, sidebar: context, plan: plan, windowControls: windowControls,
                commandSurfaceNamespace: commandSurfaceNamespace, libraryFlyout: libraryFlyout)
        )
        .overlayPreferenceValue(BrowserSidebarLibraryFlyout.CornerAnchor.self) { anchor in
            // The layout editor draws the window's chrome for itself, the
            // Library's corner included, over this one.
            if let anchor, !isUnderEditor {
                GeometryReader { proxy in
                    BrowserSidebarLibraryCornerLayer(
                        context: context, corner: proxy[anchor], space: proxy.size, presentation: libraryFlyout)
                }
            }
        }
        .animation(CrestMotion.utilityFanReveal.unlessReducingMotion(reduceMotion), value: libraryFlyout.isShown)
        .onChange(of: context.utilityPresentation.surface != nil) { _, isOpen in
            if isOpen { libraryFlyout.dismiss() }
        }
        .onChange(of: isUnderEditor) { _, isUnder in
            if isUnder { libraryFlyout.dismiss() }
        }
        .onChange(of: libraryFlyout.isShown) { _, isShown in flyoutChanged?(isShown) }
        .onDisappear { if libraryFlyout.isShown { flyoutChanged?(false) } }
    }
}
