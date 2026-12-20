import SwiftUI

/// The window's chrome as the core's device layout gives it: the side the
/// sidebar's card holds, the side across the window from it, the bars along
/// the page's top and bottom, and what holds each corner where a side and a
/// bar meet. The window draws every piece of its chrome from it, the
/// person's own layout and the one their settings describe alike.
@MainActor
struct BrowserLayoutPlan {
    // MARK: - Types

    /// One side of the window, in the order it draws: what stands above the
    /// Space's own pieces, the Space's own pieces with whatever stands among
    /// them, which page with the Space, and what stands below them.
    struct Side {
        let region: LayoutRegion
        let edge: HorizontalEdge
        /// What stands above the Space's own pieces.
        let head: [LayoutItem]
        /// The Space's own pieces and what stands among them, in order, from
        /// the first of them to the last.
        let spaceItems: [LayoutItem]
        /// The pieces that belong to the shown Space, in order: its pinned
        /// extensions, its pinned tabs and its open tabs, which its title
        /// heads.
        let spacePieces: [LayoutPiece]
        /// What stands below the Space's own pieces.
        let foot: [LayoutItem]

        /// Whether the side was given less room than its rows need, so it
        /// draws as a rail whatever width it keeps.
        private(set) var isNarrowed = false
        /// Whether the side hides for now, with the sidebar or for the page
        /// only.
        fileprivate(set) var isConcealed = false

        /// Whether the side hides until the pointer reaches its edge: as its
        /// region says, or for now.
        var hides: Bool {
            isConcealed || region.autoHides
        }

        /// Whether the side draws as a narrow rail of icons.
        var isRail: Bool {
            isNarrowed || region.extent <= Double(LayoutEdge.railMaximumWidth)
        }

        /// The side drawn as a rail, for room too narrow for its rows.
        var narrowed: Side {
            var side = self
            side.isNarrowed = true
            return side
        }

        /// Whether the side starts with a row of buttons across it.
        @MainActor var startsWithRow: Bool {
            region.items.first.flatMap(BrowserLayoutPlan.row) != nil
        }

        /// Whether the side starts with the window's buttons.
        @MainActor var holdsWindowButtons: Bool {
            BrowserLayoutPlan.startsWithWindowButtons(region.items)
        }

        /// Whether the side, holding the Space pager, mounts it: wide, with
        /// pieces of the Space's own to page. Library and Downloads open in it.
        var mountsPager: Bool {
            !isRail && !spacePieces.isEmpty
        }

        /// Whether the side holds the Space's open tabs.
        var holdsOpenTabs: Bool {
            spacePieces.contains { $0.kind == .openTabs }
        }

        @MainActor init(region: LayoutRegion) {
            self.region = region
            edge = region.edge == .trailing ? .trailing : .leading
            let pieces = region.items.map(BrowserLayoutPlan.spacePiece)
            // What stands among the Space's own pieces stays among them, and
            // pages with the Space, as does what stands beside them across
            // a wide side.
            if var first = pieces.firstIndex(where: { $0 != nil }), var last = pieces.lastIndex(where: { $0 != nil }) {
                if region.extent > Double(LayoutEdge.railMaximumWidth) {
                    let columns = BrowserLayoutGrid(width: CGFloat(region.extent)).count
                    var start = 0
                    for line in BrowserLayoutPlan.lines(of: region.items, columns: columns) {
                        let end = start + line.places.count - 1
                        if (start...end).contains(first) { first = start }
                        if (start...end).contains(last) { last = end }
                        start = end + 1
                    }
                }
                head = Array(region.items[..<first])
                spaceItems = Array(region.items[first...last])
                foot = Array(region.items[(last + 1)...])
            } else {
                head = region.items
                spaceItems = []
                foot = []
            }
            spacePieces = pieces.compactMap { $0 }
        }
    }

    /// A bar along the page's top or bottom: its rows, each a field tall,
    /// their cells a side's inset apart, in a row's band.
    struct Bar {
        /// A two-row bar's rows with the pieces that take both of them
        /// standing beside the rows, at the start and the end.
        struct Split {
            let leading: [LayoutPiece]
            let rows: [LayoutRow]
            let trailing: [LayoutPiece]
        }

        let region: LayoutRegion
        let rows: [LayoutRow]
        /// Whether the bar's one row wraps onto a second, as the window is
        /// too narrow for its pieces at their least.
        var wraps = false
        /// Whether the bar hides for now, with the sidebar or for the page
        /// only.
        fileprivate(set) var isConcealed = false
        /// The window's buttons and the sidebar's button that the window's
        /// corner holds at the bar's start, lent from the head of the sidebar
        /// along that edge. They stand still as the sidebar comes and goes,
        /// and the bar's own pieces move up beside them.
        fileprivate(set) var lead: [LayoutPiece] = []

        /// The rows the bar stands, a wrapped row's second among them.
        var rowCount: Int {
            rows.count == 1 && wraps ? 2 : rows.count
        }

        var height: CGFloat {
            BrowserLayoutPlan.barHeight(rows: rowCount)
        }

        /// Whether a corner of its own stands at one of the bar's ends.
        let holdsOwnCorner: Bool

        /// Whether the bar hides until pointed at. One beside a corner of
        /// its own stays, as the corner would otherwise stand alone. A bar
        /// that holds the window's buttons stays as its region says, as
        /// they are the window's own, but goes for now with the sidebar or
        /// for the page only, taking them along until it shows again.
        @MainActor var hides: Bool {
            guard !holdsOwnCorner else { return false }
            return isConcealed || (region.autoHides && !holdsWindowButtons)
        }

        /// How far presses reach the bar from its edge: all of it, unless
        /// it hides until pointed at and is hidden.
        @MainActor func reach(revealed: Bool) -> CGFloat {
            hides && !revealed ? BrowserLayoutPlan.revealStrip : height
        }

        /// `rows`, the bar's own or as they wrap, split around the pieces
        /// that take both rows: the run of them that starts the first row,
        /// and the run that ends it. Only a bar of two rows of its own has
        /// them; anywhere else they stand in their row.
        @MainActor func split(_ rows: [LayoutRow]) -> Split {
            guard self.rows.count == LayoutEdge.maximumBarRows, !wraps, let first = rows.first else {
                return Split(leading: [], rows: rows, trailing: [])
            }
            func spanning(_ item: LayoutItem) -> Bool {
                BrowserLayoutPlan.piece(item).map(BrowserLayoutPlan.spansRows) ?? false
            }
            let leading = first.items.prefix(while: spanning)
            let rest = first.items.dropFirst(leading.count)
            let trailing = rest.reversed().prefix(while: spanning).reversed()
            let middle = rest.dropLast(trailing.count)
            return Split(
                leading: leading.compactMap(BrowserLayoutPlan.piece),
                rows: [LayoutRow(id: first.id, items: Array(middle))] + rows.dropFirst(),
                trailing: trailing.compactMap(BrowserLayoutPlan.piece))
        }

        /// Whether the bar starts with the window's buttons, its own or
        /// the ones its corner holds.
        @MainActor var holdsWindowButtons: Bool {
            lead.contains { $0.kind == .windowButtons } || BrowserLayoutPlan.startsWithWindowButtons(region.items)
        }

        @MainActor init(region: LayoutRegion, holdsOwnCorner: Bool) {
            self.region = region
            rows = region.items.compactMap(BrowserLayoutPlan.row)
            self.holdsOwnCorner = holdsOwnCorner
        }
    }

    // MARK: - Static Variables

    /// The width and height of one cell of the layout's grid: a button's,
    /// as today's sidebar draws its buttons.
    nonisolated static let unit = CGFloat(LayoutPieceKind.unitPoints)
    /// The room between two cells side by side in a row, and between two
    /// cells one above the other in a rail.
    nonisolated static let gutter = CGFloat(LayoutPieceKind.gapPoints)
    /// The band a row of chrome takes: as tall as the window's title bar.
    nonisolated static let rowHeight = CGFloat(LayoutPieceKind.rowPoints)
    /// How tall a field stands in its row, its cells centred on it: the
    /// address field and the Space switcher's capsule.
    nonisolated static let fieldHeight = CGFloat(LayoutPieceKind.fieldPoints)
    /// The room from a wide side's full-width pieces to its edges, and
    /// between two rows of a bar's cells.
    nonisolated static let sideInset = CGFloat(LayoutPieceKind.sideInsetPoints)
    /// The room down a side between two of its pieces, and between them and
    /// the side's top and bottom: the gap today's sidebar keeps between the
    /// address field and the pinned tabs, at the person's spacing.
    static var blockGap: CGFloat { BrowserSidebarMetrics.topSectionGap }
    /// The band of a bar's first row: one unit deep, as tall as the window's
    /// title bar, whose middle the window's own buttons stand on, so the
    /// bar's row has as much room above it as below, and as deep as a rail
    /// is wide.
    nonisolated static let titleBarHeight = CGFloat(LayoutEdge.unitDepth)
    /// The room above and below a row's fields in its band.
    nonisolated static var rowInset: CGFloat { (rowHeight - fieldHeight) / 2 }
    /// The room between two rows' fields in a bar, which sets their cells a
    /// side's inset apart.
    nonisolated static var rowGap: CGFloat { sideInset - (fieldHeight - unit) }
    /// Where the window's own buttons stand from the window's leading edge,
    /// as AppKit lays them out.
    nonisolated static let windowButtonsStart: CGFloat = 19
    /// The narrowest the page gets: the window keeps the sides and this much
    /// between them, and in full screen, where the window can't grow, the
    /// side across from the sidebar gives way to keep it.
    nonisolated static let minimumPageWidth: CGFloat = 320
    /// The strip along the window's edge that shows a bar hidden until
    /// pointed at.
    nonisolated static let revealStrip: CGFloat = 5
    /// How tall the Widgets piece stands down a wide side in the editor: the
    /// deck's front widget in the look the person chose.
    static var widgetsHeight: CGFloat {
        CGFloat(BrowserDeviceAppearanceStore.shared.widgetLook.points)
    }
    /// The corners of a piece's plate in the layout editor.
    static var plateRadius: CGFloat { CrestRadius.compact + 2 }
    /// How far the layout editor's plate under the pinned tabs holds their
    /// tiles in from its edge, as a container holds what it contains.
    static var tileInset: CGFloat { BrowserSidebarMetrics.containerPadding }
    /// How far `units` grid units reach, with the gutters between them.
    nonisolated static func span(_ units: Int) -> CGFloat {
        CGFloat(units) * unit + CGFloat(max(0, units - 1)) * gutter
    }

    /// The least `piece`, standing `height` tall down a side, shrinks to
    /// where the side runs short: its fewest units. A control, the address
    /// field and, down a wide side, the pinned tabs, which stand as tall as
    /// their grid, keep their height.
    static func leastHeight(of piece: LayoutPiece, standing height: CGFloat, inRail: Bool) -> CGFloat {
        guard piece.kind.controlUnits == nil, piece.kind != .addressField, inRail || piece.kind != .pinnedTabs,
            let units = inRail ? piece.kind.rail ?? piece.kind.bar : piece.kind.side
        else { return height }
        let least = max(1, Int(units.minimum))
        let pitch = inRail ? nil : rowPitch(of: piece.kind)
        return min(height, pitch.map { CGFloat(least) * $0 } ?? span(least))
    }

    /// Whether `piece` grows down a wide side into what the side has left.
    nonisolated static func growsDownSide(_ piece: LayoutPiece) -> Bool {
        piece.kind.controlUnits == nil && piece.grows && piece.kind.side?.grows == true
    }

    /// Whether a piece of `kind` down a wide side takes rows by what it
    /// holds, as the pinned tabs do, whose rows are how many rows of pins
    /// it holds, rather than growing into them.
    nonisolated static func spreadsOverRows(_ kind: LayoutPieceKind) -> Bool {
        kind == .pinnedTabs
    }

    /// How tall `piece` stands down a wide side at the rows it is given,
    /// for a piece that may grow there but doesn't; nil for one that grows
    /// or draws its own height.
    static func rowsHeight(of piece: LayoutPiece) -> CGFloat? {
        guard piece.kind.controlUnits == nil, !piece.grows, piece.kind.side?.grows == true else { return nil }
        let rows = max(1, Int(piece.units))
        return rowPitch(of: piece.kind).map { CGFloat(rows) * $0 } ?? span(rows)
    }

    /// How far apart the rows of a piece of `kind` stand down a wide side,
    /// where its rows are what it lists rather than grid cells: the Space's
    /// open tabs, whose rows are tab rows, the Space's title the first, at
    /// the person's tab size and spacing. Nil for any other kind.
    static func rowPitch(of kind: LayoutPieceKind) -> CGFloat? {
        guard kind == .openTabs else { return nil }
        let density = BrowserSidebarDensity.current
        let separation = density.rowSeparation(hasBorders: BrowserDeviceAppearanceStore.shared.tabs.borders == .all)
        return density.rowHeight(base: CrestLayout.sidebarRowHeight, touch: false) + CGFloat(separation)
    }

    /// The share of what a wide side has left that the pieces of `items`
    /// take beside the other blocks that grow: the largest of those that
    /// grow.
    @MainActor static func weight(of items: [LayoutItem]) -> Int {
        items.compactMap(piece).filter(growsDownSide).map { Int($0.weight) }.max() ?? 1
    }

    /// Whether `kind` stands a field tall in its row rather than a cell.
    nonisolated static func standsAsField(_ kind: LayoutPieceKind) -> Bool {
        kind == .addressField || kind == .spaceSwitcher || kind == .spaceSelector || kind == .widgets
    }

    /// The room above and below a bar's fields in its first row's band,
    /// along the window's top and bottom alike.
    nonisolated static var barRowInset: CGFloat { (titleBarHeight - fieldHeight) / 2 }

    /// How tall a bar of `rows` rows stands: its first row's band, one unit
    /// deep, and a field and the room between rows for each further row.
    nonisolated static func barHeight(rows: Int) -> CGFloat {
        rows <= 0 ? 0 : titleBarHeight + CGFloat(rows - 1) * (fieldHeight + rowGap)
    }

    /// The room between a bar's two rows of cells, which what stands in
    /// both rows' cells keeps between its own: from one row's cells to the
    /// next's.
    nonisolated static var barLineSpacing: CGFloat { fieldHeight + rowGap - unit }

    /// How tall a piece that takes both rows of a two-row bar stands: two
    /// fields and the room between them.
    nonisolated static var spanningHeight: CGFloat {
        CGFloat(LayoutEdge.maximumBarRows) * fieldHeight + CGFloat(LayoutEdge.maximumBarRows - 1) * rowGap
    }

    /// Whether `piece` takes both rows of a two-row bar, as a piece with a
    /// form for that does at that breadth.
    nonisolated static func spansRows(_ piece: LayoutPiece) -> Bool {
        piece.kind.spansBarRows && piece.breadth == LayoutEdge.maximumBarRows
    }

    // MARK: - Variables

    let layout: DeviceLayout
    /// The side the sidebar's card holds: the one with the Space's open
    /// tabs, or the first side open.
    private(set) var primary: Side?
    /// The side across the window from the sidebar.
    private(set) var secondary: Side?
    private(set) var top: Bar?
    private(set) var bottom: Bar?

    // MARK: - Initializers

    /// The plan for `layout`, or one with no chrome before the core gives
    /// the window its layout, which it does before any window opens.
    @MainActor init(_ layout: DeviceLayout?) {
        let none = DeviceLayout(schema: 1, revision: 0, isCustomized: false, isReadOnly: true, regions: [], corners: [])
        self.init(editing: layout ?? none)
    }

    /// The plan for `layout` whatever it follows, as the window and the
    /// layout editor draw it.
    @MainActor init(editing layout: DeviceLayout) {
        self.layout = layout
        let sides = layout.regions.filter { $0.edge.isSide && $0.extent > 0 }.map(Side.init)
        let primary = sides.first { $0.holdsOpenTabs } ?? sides.first
        self.primary = primary
        secondary = sides.first { $0.edge != primary?.edge }
        top = Self.bar(in: layout, edge: .top)
        bottom = Self.bar(in: layout, edge: .bottom)
    }

    // MARK: - Actions - Hiding

    /// The plan with the sides and bars marked to hide with the sidebar
    /// hidden, while `sidebarHidden`, and every one hidden while the window
    /// shows `pageOnly`. The sidebar's own side hides as the sidebar does.
    func concealing(sidebarHidden: Bool, pageOnly: Bool) -> BrowserLayoutPlan {
        func conceals(_ region: LayoutRegion) -> Bool {
            pageOnly || (sidebarHidden && region.hidesWithSidebar)
        }
        var plan = self
        if let top, conceals(top.region) { plan.top?.isConcealed = true }
        if let bottom, conceals(bottom.region) { plan.bottom?.isConcealed = true }
        if let secondary, conceals(secondary.region) { plan.secondary?.isConcealed = true }
        if !pageOnly, !plan.holdHeadInCorner(), sidebarHidden { plan.lendWindowButtons() }
        return plan
    }

    /// Holds the window's buttons, and the sidebar's button beside them,
    /// from the head of a sidebar along the window's leading edge in the
    /// window's corner, at the start of a top bar that stays on show,
    /// whether or not the sidebar shows: they keep their place as it comes
    /// and goes. Says whether the corner holds them; a bar that starts with
    /// the window's buttons of its own takes the sidebar's button in its row
    /// instead, while the sidebar is hidden.
    private mutating func holdHeadInCorner() -> Bool {
        let lent = lentHead
        guard !lent.isEmpty, primary?.edge == .leading, var bar = top, let row = bar.rows.first,
            !Self.startsWithWindowButtons(row.items)
        else { return false }
        dropHead(lent.count)
        bar.lead = lent.compactMap(Self.piece)
        top = bar
        return true
    }

    /// The window's buttons, and the sidebar's button beside them, lent from
    /// the head of the sidebar's side to the start of a top bar that stays
    /// on show, which reaches the window's corner while the sidebar is
    /// hidden: the window keeps its buttons where they stand, and the way
    /// back to its sidebar beside them. A bar that starts with the window's
    /// buttons of its own takes the sidebar's button after them.
    private mutating func lendWindowButtons() {
        let lent = lentHead
        guard !lent.isEmpty, let top, let barIndex = top.region.items.firstIndex(where: { Self.row($0) != nil }),
            let barRow = Self.row(top.region.items[barIndex])
        else { return }
        let ownButtons = barRow.items.prefix { Self.piece($0)?.kind == .windowButtons }.count
        dropHead(lent.count)
        var barRegion = top.region
        var barItems = barRow.items
        barItems.insert(contentsOf: lent, at: ownButtons)
        barRegion.items[barIndex] = .layoutRow(LayoutRow(id: barRow.id, items: barItems))
        var bar = Bar(region: barRegion, holdsOwnCorner: top.holdsOwnCorner)
        bar.wraps = top.wraps
        bar.isConcealed = top.isConcealed
        self.top = bar
    }

    /// The sidebar without the first `count` pieces of the row its side
    /// leads with, which it lends a top bar.
    private mutating func dropHead(_ count: Int) {
        guard let primary, let head = primary.region.items.first, let row = Self.row(head) else { return }
        var region = primary.region
        region.items[0] = .layoutRow(LayoutRow(id: row.id, items: Array(row.items.dropFirst(count))))
        var side = Side(region: region)
        if primary.isNarrowed { side = side.narrowed }
        side.isConcealed = primary.isConcealed
        self.primary = side
    }

    /// What the sidebar lends a top bar while it is hidden: the window's
    /// buttons and its own button its side leads with, when a top bar with
    /// a row stays on show.
    private var lentHead: [LayoutItem] {
        guard let primary, let top, !top.hides, let head = primary.region.items.first, let row = Self.row(head),
            top.region.items.contains(where: { Self.row($0) != nil })
        else { return [] }
        return Array(
            row.items.prefix { item in
                Self.piece(item).map { $0.kind == .windowButtons || $0.kind == .sidebarButton } ?? false
            })
    }

    /// Whether the sidebar lends the window's buttons to a top bar while it
    /// is hidden.
    private var lendsWindowButtons: Bool {
        lentHead.contains { Self.piece($0)?.kind == .windowButtons }
    }

    // MARK: - Actions - Wrapping

    /// The second row of a bar whose one row wraps.
    static let wrappedRowID = UUID(uuidString: "3C6A1E52-7B0D-4F8E-9A21-5D4C8B7E2F60")!

    /// The plan with the one-row bars along `edges` wrapped onto a second
    /// row.
    func wrapping(_ edges: Set<LayoutEdge>) -> BrowserLayoutPlan {
        var plan = self
        if let top, edges.contains(top.region.edge) { plan.top?.wraps = true }
        if let bottom, edges.contains(bottom.region.edge) { plan.bottom?.wraps = true }
        return plan
    }

    /// `row` across a bar `columns` columns wide: as it is while its pieces
    /// fit there at their least, or else in two rows, the pieces that fit
    /// in order on the first and the rest on the second.
    @MainActor static func wrap(_ row: LayoutRow, across columns: Int) -> [LayoutRow] {
        var first: [LayoutItem] = []
        var rest: [LayoutItem] = []
        var used = 0
        for item in row.items {
            let needs = pieces(in: item).map(leastColumns(of:)).reduce(0, +)
            if rest.isEmpty, first.isEmpty || used + needs <= columns {
                first.append(item)
                used += needs
            } else {
                rest.append(item)
            }
        }
        guard !rest.isEmpty else { return [row] }
        return [LayoutRow(id: row.id, items: first), LayoutRow(id: wrappedRowID, items: rest)]
    }

    // MARK: - Actions - Window

    /// What the bars and the side across from the sidebar take from the
    /// page. A bar that hides until pointed at takes none of it, and takes
    /// presses only along the edge until it shows.
    @MainActor func stageInsets(
        revealingTop: Bool, revealingBottom: Bool, revealingSecondary: Bool, sidebarWidth: CGFloat
    ) -> BrowserShellStageInsets {
        let secondaryHides = secondary?.hides ?? false
        return BrowserShellStageInsets(
            top: pageDepth(of: top),
            bottom: pageDepth(of: bottom),
            secondaryWidth: secondaryWidth,
            secondaryFloats: secondaryHides,
            secondaryReach: secondaryHides && !revealingSecondary ? Self.revealStrip : nil,
            topReach: top.map { $0.reach(revealed: revealingTop) } ?? 0,
            bottomReach: bottom.map { $0.reach(revealed: revealingBottom) } ?? 0,
            pageFloor: pageFloor,
            reach: stageReach,
            topLead: topLeadWidth(on: barGrid(sidebarWidth: sidebarWidth)))
    }

    /// How far along the top bar from the window's leading edge the pieces
    /// its corner holds reach, on `grid`: their columns past the bar's
    /// inset, and the gap before the bar's own, or nothing where it holds
    /// none.
    @MainActor func topLeadWidth(on grid: BrowserLayoutGrid) -> CGFloat {
        guard let lead = top?.lead, !lead.isEmpty else { return 0 }
        let spans = lead.map { grid.span($0.kind.controlUnits ?? max(1, Int($0.units))) }
        return BrowserLayoutGrid.inset + spans.reduce(0, +) + grid.gap * CGFloat(spans.count)
    }

    /// How far the page's frame stands in from the window's edge along
    /// `bar`: the bar's depth, less the border the page draws inside its
    /// frame, so the page stands as far from the bar's last row as the
    /// window's edge does from its first, whatever the border.
    @MainActor private func pageDepth(of bar: Bar?) -> CGFloat {
        guard let bar, !bar.hides else { return 0 }
        let border = BrowserChromeAppearance.device(windowCornerRadius: nil)
            .pageInsets(docked: false, direction: .leftToRight).top
        return max(0, bar.height - border)
    }

    /// How many pins the layout's Pinned Tabs hold in a window whose
    /// sidebar keeps `sidebarWidth`: down a wide side, as many rows of the
    /// sidebar's grid as the piece takes, and a cell each along a bar, a
    /// row or a rail, in both rows of a bar it takes both of. Nil where the
    /// layout shows none.
    @MainActor func pinsHeld(sidebarWidth: CGFloat) -> Int? {
        for side in [primary, secondary].compactMap({ $0 }) where !side.isRail {
            let width = side.edge == primary?.edge ? primaryWidth(keeping: sidebarWidth) : secondaryWidth
            let grid = BrowserLayoutGrid(width: width)
            for place in Self.lines(of: side.spaceItems, columns: grid.count).flatMap(\.places) {
                guard let piece = Self.piece(place.item), piece.kind == .pinnedTabs else { continue }
                let perRow = BrowserPinnedTabReorderLayout(ids: [])
                    .applyingPreferences(width: grid.span(place.columns), touch: false).rowCapacity
                return Int(piece.units) * max(1, perRow)
            }
        }
        // Beside a two-row bar's rows, a cell each in both of them.
        for bar in [top, bottom].compactMap({ $0 }) {
            let split = bar.split(bar.rows)
            if let piece = (split.leading + split.trailing).first(where: { $0.kind == .pinnedTabs }) {
                return Int(piece.units) * LayoutEdge.maximumBarRows
            }
        }
        let items = layout.regions.flatMap(\.items) + ownCorners.flatMap(\.items)
        return items.flatMap(Self.pieces(in:)).first { $0.kind == .pinnedTabs }.map { Int($0.units) }
    }

    /// The narrowest the page gets: the layout's floor, or wider where a bar
    /// across it needs more columns for what its rows keep in view.
    @MainActor var pageFloor: CGFloat {
        let rows = [top, bottom].compactMap { $0 }.flatMap(\.rows)
        let columns = rows.map(leastColumns(of:)).max() ?? 0
        return max(Self.minimumPageWidth, BrowserLayoutGrid.standard.span(columns) + 2 * BrowserLayoutGrid.inset)
    }

    /// The width of the side across from the sidebar: the width the layout
    /// gives it, or a wide side's least width when its rows need more.
    @MainActor var secondaryWidth: CGFloat {
        guard let secondary else { return 0 }
        let width = CGFloat(secondary.region.extent)
        return secondary.isRail ? width : max(width, leastWideWidth(of: secondary))
    }

    /// The sidebar's width when it draws as a rail, which keeps the width
    /// the layout gives it; nil for a wide sidebar, whose width each window
    /// keeps.
    var primaryRailWidth: CGFloat? {
        guard let primary, primary.isRail else { return nil }
        return CGFloat(primary.region.extent)
    }

    /// The sidebar's width in a window that keeps `width` for it: a rail's
    /// own, or the window's, though never narrower than its rows need.
    @MainActor func primaryWidth(keeping width: CGFloat) -> CGFloat {
        guard let primary else { return width }
        return primaryRailWidth ?? max(width, leastWideWidth(of: primary))
    }

    /// The columns the bars carry across the page: the sidebar's, in a
    /// window that keeps `sidebarWidth` for it, or a standard sidebar's
    /// where the sidebar is a rail or there is none.
    @MainActor func barGrid(sidebarWidth: CGFloat) -> BrowserLayoutGrid {
        guard let primary, !primary.isRail else { return .standard }
        return BrowserLayoutGrid(width: primaryWidth(keeping: sidebarWidth))
    }

    /// The narrowest a wide side draws with every row's pieces that never
    /// fold in view, each on its columns; narrower, it draws as a rail.
    @MainActor func leastWideWidth(of side: Side) -> CGFloat {
        // A corner of its own beside the side is as wide as the side.
        let corners = ownCorners.filter { $0.corner.side == side.region.edge }.map(Self.row(of:))
        let rows = side.region.items.compactMap(Self.row) + corners
        let columns = rows.map(leastColumns(of:)).max() ?? 0
        return max(
            2 * BrowserLayoutGrid.inset, BrowserLayoutGrid.floor(columns: columns, gap: BrowserLayoutGrid.spacedGap))
    }

    /// The narrowest a person drags a wide side: as narrow as keeps every
    /// piece of its widest row on its columns, room that holds nothing
    /// aside.
    @MainActor func dragFloor(of side: Side) -> CGFloat {
        let rows = side.region.items.compactMap(Self.row)
        let columns = rows.map { row in
            Self.pieces(in: .layoutRow(row)).filter { $0.kind != .flexibleSpace }.map(Self.leastColumns(of:))
                .reduce(0, +)
        }
        return max(
            leastWideWidth(of: side),
            BrowserLayoutGrid.floor(columns: columns.max() ?? 0, gap: BrowserLayoutGrid.spacedGap))
    }

    /// The fewest columns `row` needs to keep in view what never folds, and
    /// the More button when anything it can do folds.
    @MainActor func leastColumns(of row: LayoutRow) -> Int {
        let pieces = Self.pieces(in: .layoutRow(row))
        let kept = pieces.filter(keepsInView)
        let foldsIntoMenu = pieces.contains { !keepsInView($0) && BrowserLayoutRowOverflow.offers($0.kind) }
        return kept.map(Self.leastColumns(of:)).reduce(0, +) + (foldsIntoMenu ? 1 : 0)
    }

    /// How much wider than its kind's least a field stands for each button
    /// it keeps at its edges past the first.
    nonisolated static let heldButtonReach: CGFloat = 26

    /// The narrowest `piece` draws across a row: its kind's least, and a
    /// field's more for each button it keeps at its edges past the first,
    /// rounded up to whole columns. A button shown on hover floats over the
    /// address and takes nothing.
    nonisolated static func leastWidth(of piece: LayoutPiece) -> CGFloat {
        let least = CGFloat(piece.kind.minimumWidth)
        let kept = piece.holds?.filter { !$0.showsOnHover }.count ?? 0
        guard kept > 1 else { return least }
        let gap = BrowserLayoutGrid.designedGap
        let columns = BrowserLayoutGrid.columns(reaching: least + CGFloat(kept - 1) * heldButtonReach, gap: gap)
        return CGFloat(columns) * BrowserLayoutGrid.designedColumn + CGFloat(columns - 1) * gap
    }

    /// The fewest of a wide side's columns `piece` narrows to: its kind's,
    /// and a field's more for the buttons it keeps, as across a row.
    nonisolated static func leastSideColumns(of piece: LayoutPiece) -> Int {
        let least = Int(piece.kind.sideColumns)
        guard least > 0, leastWidth(of: piece) > CGFloat(piece.kind.minimumWidth) else { return least }
        let reach = BrowserLayoutGrid.columns(reaching: leastWidth(of: piece), gap: BrowserLayoutGrid.designedGap)
        return max(least, reach)
    }

    /// The fewest columns `piece` takes across a row: a control's, a
    /// growing piece's least, or its units, whichever is fewer.
    @MainActor static func leastColumns(of piece: LayoutPiece) -> Int {
        if let units = piece.kind.controlUnits { return Int(units) }
        let least =
            piece.kind.minimumWidth > 0
            ? BrowserLayoutGrid.columns(reaching: leastWidth(of: piece), gap: BrowserLayoutGrid.spacedGap)
            : 0
        if piece.grows || piece.kind == .flexibleSpace { return least }
        return min(least, max(1, Int(piece.units)))
    }

    /// Whether `piece` stays in view in a row however narrow: a piece every
    /// layout needs, as the window's buttons and the Space's open tabs are,
    /// the Site Controls, and the address field while the field is where the
    /// page's prompts ask.
    @MainActor func keepsInView(_ piece: LayoutPiece) -> Bool {
        piece.kind.isRequired || piece.kind == .siteControls
            || (piece.kind == .addressField && !showsSiteControlsAlone)
    }

    /// Whether a Site Controls piece of its own stands where it shows, in a
    /// side or a bar that doesn't hide, so the page's prompts ask there and
    /// the address field drops its own button.
    @MainActor var showsSiteControlsAlone: Bool {
        let regions =
            [primary?.region, secondary?.region] + [top, bottom].map { $0?.hides == false ? $0?.region : nil }
        let items = regions.compactMap { $0 }.flatMap(\.items) + ownCorners.flatMap(\.items)
        return items.contains { Self.pieces(in: $0).contains { $0.kind == .siteControls } }
    }

    /// Whether an address field stands where it carries the Site Controls:
    /// in a bar or a wide side. A rail's field is only Open Location.
    @MainActor var placesFieldWithSiteControls: Bool {
        let regions =
            [primary, secondary].compactMap { $0 }.filter { !$0.isRail }.map(\.region)
            + [top, bottom].compactMap { $0?.region }
        let items = regions.flatMap(\.items) + ownCorners.flatMap(\.items)
        return items.contains { Self.pieces(in: $0).contains { $0.kind == .addressField } }
    }

    /// Whether the address field stands on screen as a field: in a bar or a
    /// wide side that shows, the sidebar's while `sidebarShown`, or a corner
    /// of its own.
    @MainActor func showsAddressField(sidebarShown: Bool) -> Bool {
        let bars = [top, bottom].compactMap { $0 }.filter { !$0.isConcealed }.map(\.region.items)
        let sides = [sidebarShown ? primary : nil, secondary].compactMap { $0 }.filter { !$0.isRail && !$0.isConcealed }
        let corners = layout.corners.filter(\.owner.holdsPieces).map(\.items)
        return (bars + sides.map(\.region.items) + corners).contains { items in
            items.contains { Self.pieces(in: $0).contains { $0.kind == .addressField } }
        }
    }

    /// Whether the sidebar's card carries the window's buttons as it slides,
    /// which wait off it until it lands. A sidebar that lends them to a top
    /// bar while it hides leaves them where they stand instead, in the
    /// window's corner either way.
    var sidebarCarriesWindowControls: Bool {
        (primary?.holdsWindowButtons ?? false) && !lendsWindowButtons
    }

    /// Whether a page's prompts ask in the sidebar: where the sidebar holds
    /// the Site Controls, or the address field with none standing alone.
    @MainActor var sidebarHoldsSiteRoute: Bool {
        guard let primary else { return false }
        let pieces = primary.region.items.flatMap(Self.pieces)
        if showsSiteControlsAlone { return pieces.contains { $0.kind == .siteControls } }
        return pieces.contains { $0.kind == .addressField }
    }

    /// Whether the layout places a piece of `kind` anywhere, a button the
    /// address field holds among them.
    @MainActor func places(_ kind: LayoutPieceKind) -> Bool {
        let items = layout.regions.flatMap(\.items) + layout.corners.flatMap(\.items)
        return items.contains { item in
            Self.pieces(in: item).contains { piece in
                piece.kind == kind || (piece.kind.holdsButtons && heldButtons(of: piece).contains { $0.kind == kind })
            }
        }
    }

    // MARK: - Actions - Library

    /// The kinds of button that open the Library.
    static let opensLibrary: Set<LayoutPieceKind> = [.library, .archive, .history, .downloads]

    /// Whether the Library opens as a sidebar of its own over the page:
    /// where no wide side holds the Space's pieces for it to cover.
    var libraryStandsAlone: Bool {
        primary?.mountsPager != true
    }

    /// The window's edge the Library's own sidebar slides in from: that of
    /// the side holding a button that opens it, or of the end of the bar
    /// the button stands toward. A button before a bar row's first piece
    /// that grows stands toward its start, one after it toward its end.
    @MainActor var libraryEdge: HorizontalEdge {
        let opens = { (piece: LayoutPiece) in
            Self.opensLibrary.contains(piece.kind)
                || (piece.kind.holdsButtons && heldButtons(of: piece).contains { Self.opensLibrary.contains($0.kind) })
        }
        for side in [primary, secondary].compactMap({ $0 })
        where side.region.items.contains(where: { Self.pieces(in: $0).contains(where: opens) }) {
            return side.edge
        }
        for bar in [top, bottom].compactMap({ $0 }) {
            for row in bar.rows {
                let pieces = Self.pieces(in: .layoutRow(row))
                guard let index = pieces.firstIndex(where: opens) else { continue }
                if let growing = pieces.firstIndex(where: \.grows), growing != index {
                    return index < growing ? .leading : .trailing
                }
                return index * 2 < pieces.count ? .leading : .trailing
            }
        }
        return primary?.edge ?? .leading
    }

    // MARK: - Actions - Corners

    /// The corner `corner` as the window draws it, once what is open
    /// decides: a corner with its side or its bar closed is its side's, as
    /// is one its bar would run across while the bar hides.
    @MainActor func corner(_ corner: LayoutCorner) -> LayoutCornerRegion {
        let sides = LayoutCornerRegion(corner: corner, owner: .side, items: [])
        guard side(along: corner.side) != nil, let bar = bar(along: corner.bar),
            let held = layout.corners.first(where: { $0.corner == corner })
        else { return sides }
        if held.owner == .bar, bar.hides { return sides }
        return held
    }

    /// The corners of its own the window draws, each with its pieces.
    @MainActor var ownCorners: [LayoutCornerRegion] {
        LayoutCorner.all.map(corner).filter(\.owner.holdsPieces)
    }

    /// The open side along `edge`, if any.
    func side(along edge: LayoutEdge) -> Side? {
        [primary, secondary].compactMap { $0 }.first { $0.region.edge == edge }
    }

    /// Whether the Space's pinned tabs stand above `piece`, one of the
    /// Space's own, in its side's page.
    func followsPinnedTabs(_ piece: LayoutPiece) -> Bool {
        let side = [primary, secondary].compactMap { $0 }.first { $0.spacePieces.contains { $0.id == piece.id } }
        return side?.spacePieces.prefix { $0.id != piece.id }.contains { $0.kind == .pinnedTabs } == true
    }

    /// The bar along `edge`, if it is open.
    func bar(along edge: LayoutEdge) -> Bar? {
        edge == .top ? top : edge == .bottom ? bottom : nil
    }

    /// How far `side` stands back from the window's top and bottom, where
    /// its bar or a corner of its own takes the corner.
    @MainActor func insets(of side: Side) -> EdgeInsets {
        EdgeInsets(
            top: taken(by: side, along: .top), leading: 0, bottom: taken(by: side, along: .bottom), trailing: 0)
    }

    @MainActor private func taken(by side: Side, along edge: LayoutEdge) -> CGFloat {
        guard let bar = bar(along: edge),
            self.corner(LayoutCorner.at(side: side.region.edge, bar: edge)).owner.takesFromSide
        else { return 0 }
        return bar.height
    }

    /// The corner at `bar`'s `end` when the bar or a corner of its own
    /// stands over the side there, rather than the side running through it.
    @MainActor func reach(of bar: Bar, toward end: HorizontalEdge) -> LayoutCornerRegion? {
        let held = corner(LayoutCorner.at(side: end == .leading ? .leading : .trailing, bar: bar.region.edge))
        return held.owner.takesFromSide ? held : nil
    }

    /// How far below the window's top the sidebar hangs while it floats
    /// over the page: under the top bar, which runs over the side's place
    /// while the sidebar is hidden, so what the bar holds stays in reach;
    /// nil while there is no top bar, or it hides until pointed at.
    @MainActor var floatingSidebarTop: CGFloat? {
        top.flatMap { $0.hides ? nil : $0.height }
    }

    /// Whether either bar stands over the side at `end`, or the window's
    /// corner holds pieces at the top bar's start there.
    @MainActor func barsReach(toward end: HorizontalEdge) -> Bool {
        let leads = end == .leading && !(top?.lead.isEmpty ?? true)
        return leads || [top, bottom].compactMap { $0 }.contains { reach(of: $0, toward: end) != nil }
    }

    /// The corners where each bar reaches over a side, as the window's
    /// stage lays the bars out.
    @MainActor var stageReach: BrowserShellStageInsets.Reach {
        BrowserShellStageInsets.Reach(
            topLeading: top.map { reach(of: $0, toward: .leading) != nil } ?? false,
            topTrailing: top.map { reach(of: $0, toward: .trailing) != nil } ?? false,
            bottomLeading: bottom.map { reach(of: $0, toward: .leading) != nil } ?? false,
            bottomTrailing: bottom.map { reach(of: $0, toward: .trailing) != nil } ?? false)
    }

    /// The row a corner of its own draws its pieces in, with an identity
    /// each corner keeps.
    @MainActor static func row(of corner: LayoutCornerRegion) -> LayoutRow {
        LayoutRow(id: cornerRowIDs[corner.corner.tag % cornerRowIDs.count], items: corner.items)
    }

    /// Whether `row` holds anything but Flexible Spaces, which draw nothing
    /// outside the editor.
    @MainActor static func holdsPieces(_ row: LayoutRow) -> Bool {
        row.items.contains { piece($0)?.kind != .flexibleSpace }
    }

    /// Whether `id` names a corner's row rather than one a region holds.
    static func isCornerRow(_ id: UUID) -> Bool {
        cornerRowIDs.contains(id)
    }

    private static let cornerRowIDs: [UUID] = (0..<4).map { index in
        UUID(uuidString: "C0A4E500-0000-4000-8000-00000000000\(index)") ?? UUID()
    }

    // MARK: - Actions - Held Buttons

    /// The identities today's field gives the buttons it holds, which keep
    /// them once the person names the field's buttons.
    private nonisolated static let standardSiteControlsID = UUID(uuidString: "8E1B6C1A-3F0D-4C52-9A0B-5D1B2E7C4F10")!
    private nonisolated static let standardCopyLinkID = UUID(uuidString: "8E1B6C1A-3F0D-4C52-9A0B-5D1B2E7C4F11")!

    /// The buttons today's field holds at its end, from the address out:
    /// Copy Link while the person turned it on, then the Site Controls,
    /// unless they stand on their own.
    nonisolated static func standardHolds(showsSiteControls: Bool, showsCopyLink: Bool) -> [LayoutHeldButton] {
        var holds: [LayoutHeldButton] = []
        if showsCopyLink {
            holds.append(LayoutHeldButton(id: standardCopyLinkID, kind: .copyLink, leads: false, showsOnHover: false))
        }
        if showsSiteControls {
            holds.append(
                LayoutHeldButton(id: standardSiteControlsID, kind: .siteControls, leads: false, showsOnHover: false))
        }
        return holds
    }

    /// The buttons `field` holds, in order: those it names, or today's.
    @MainActor func heldButtons(of field: LayoutPiece) -> [LayoutHeldButton] {
        field.holds
            ?? Self.standardHolds(
                showsSiteControls: !showsSiteControlsAlone,
                showsCopyLink: BrowserDeviceAppearanceStore.shared.address.showsCopyURLButton)
    }

    // MARK: - Actions - Items

    /// Every piece `item` is or holds.
    @MainActor static func pieces(in item: LayoutItem) -> [LayoutPiece] {
        item.visit(with: PieceCollector())
    }

    @MainActor private static func bar(in layout: DeviceLayout, edge: LayoutEdge) -> Bar? {
        guard let region = layout.regions.first(where: { $0.edge == edge }), region.extent > 0 else { return nil }
        let holdsOwnCorner = layout.corners.contains { corner in
            corner.corner.bar == edge && corner.owner.holdsPieces
                && layout.regions.contains { $0.edge == corner.corner.side && $0.extent > 0 }
        }
        let bar = Bar(region: region, holdsOwnCorner: holdsOwnCorner)
        return bar.rows.isEmpty ? nil : bar
    }

    @MainActor private static func spacePiece(_ item: LayoutItem) -> LayoutPiece? {
        piece(item).flatMap { $0.kind.isPerSpace ? $0 : nil }
    }

    /// The piece `item` is, when it is one.
    @MainActor static func piece(_ item: LayoutItem) -> LayoutPiece? {
        item.visit(with: PieceReader())
    }

    /// The row `item` is, when it is one.
    @MainActor static func row(_ item: LayoutItem) -> LayoutRow? {
        item.visit(with: RowReader())
    }

    @MainActor static func startsWithWindowButtons(_ items: [LayoutItem]) -> Bool {
        guard let first = items.first, let row = row(first), let lead = row.items.first else { return false }
        return pieces(in: lead).first?.kind == .windowButtons
    }

    /// An item with the identity it keeps wherever it moves, so a list of
    /// them animates each item to its new place.
    struct Placed: Identifiable {
        let item: LayoutItem
        let id: UUID
    }

    /// The identity `item` keeps wherever it moves.
    @MainActor static func identity(_ item: LayoutItem) -> UUID {
        item.visit(with: IdentityReader())
    }

    /// `items`, each with its identity.
    @MainActor static func placed(_ items: [LayoutItem]) -> [Placed] {
        items.map { Placed(item: $0, id: identity($0)) }
    }

    /// Items that stand side by side across a wide side, each over the
    /// columns it takes.
    struct Line: Identifiable {
        /// An item of the line: the first of the side's columns it stands
        /// over, counting from zero, and how many it takes.
        struct Place: Identifiable {
            let item: LayoutItem
            let id: UUID
            let first: Int
            let columns: Int
        }

        let places: [Place]

        var id: UUID { places[0].id }

        /// Whether the line is one item across the side's whole width, as
        /// every line was before pieces took part of it.
        func isWhole(of columns: Int) -> Bool {
            places.count == 1 && places[0].first == 0 && places[0].columns >= columns
        }
    }

    /// `items` down a wide side `columns` columns across, in lines: a row,
    /// or a piece that takes the whole width, on a line of its own; pieces
    /// that take some of the columns beside one another while they fit;
    /// and a piece that takes the width it is left filling the rest of the
    /// line before it where that holds the fewest columns it narrows to.
    @MainActor static func lines(of items: [LayoutItem], columns: Int) -> [Line] {
        var lines: [Line] = []
        var open: [Line.Place] = []
        var used = 0
        func close() {
            guard !open.isEmpty else { return }
            lines.append(Line(places: open))
            open = []
            used = 0
        }
        for item in items {
            let id = identity(item)
            guard let piece = piece(item), piece.kind.sideColumns > 0 else {
                close()
                lines.append(Line(places: [.init(item: item, id: id, first: 0, columns: columns)]))
                continue
            }
            let least = min(columns, Self.leastSideColumns(of: piece))
            guard piece.breadth > 0 else {
                if columns - used < least { close() }
                open.append(.init(item: item, id: id, first: used, columns: columns - used))
                close()
                continue
            }
            let taken = min(columns, max(least, Int(piece.breadth)))
            if used + taken > columns { close() }
            open.append(.init(item: item, id: id, first: used, columns: taken))
            used += taken
            if used >= columns { close() }
        }
        close()
        return lines
    }

    // MARK: - Types - Visitors

    @MainActor
    private struct IdentityReader: LayoutItemVisitor {
        func layoutKeptItem(_ value: LayoutKeptItem) -> UUID { value.id }
        func layoutPiece(_ value: LayoutPiece) -> UUID { value.id }
        func layoutRow(_ value: LayoutRow) -> UUID { value.id }
    }

    @MainActor
    private struct PieceCollector: LayoutItemVisitor {
        func layoutKeptItem(_ value: LayoutKeptItem) -> [LayoutPiece] { [] }
        func layoutPiece(_ value: LayoutPiece) -> [LayoutPiece] { [value] }
        func layoutRow(_ value: LayoutRow) -> [LayoutPiece] { value.items.flatMap { $0.visit(with: self) } }
    }

    @MainActor
    private struct PieceReader: LayoutItemVisitor {
        func layoutKeptItem(_ value: LayoutKeptItem) -> LayoutPiece? { nil }
        func layoutPiece(_ value: LayoutPiece) -> LayoutPiece? { value }
        func layoutRow(_ value: LayoutRow) -> LayoutPiece? { nil }
    }

    @MainActor
    private struct RowReader: LayoutItemVisitor {
        func layoutKeptItem(_ value: LayoutKeptItem) -> LayoutRow? { nil }
        func layoutPiece(_ value: LayoutPiece) -> LayoutRow? { nil }
        func layoutRow(_ value: LayoutRow) -> LayoutRow? { value }
    }
}

extension LayoutCorner {
    /// The corner where the side along `side` meets the bar along `bar`.
    static func at(side: LayoutEdge, bar: LayoutEdge) -> LayoutCorner {
        all.first { $0.side == side && $0.bar == bar } ?? .topLeading
    }
}
