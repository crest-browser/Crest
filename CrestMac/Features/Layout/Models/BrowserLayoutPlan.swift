import SwiftUI

/// The window's chrome as the person customized it, read from the core's
/// device layout: the side the sidebar's card holds, the side across the
/// window from it, and the bars along the page's top and bottom.
///
/// There is no plan while the layout follows the person's settings: the
/// window then draws today's chrome exactly as it always has.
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
        /// tabs, its title and its open tabs.
        let spacePieces: [LayoutPiece]
        /// What stands below the Space's own pieces.
        let foot: [LayoutItem]

        /// Whether the side was given less room than its rows need, so it
        /// draws as a rail whatever width it keeps.
        private(set) var isNarrowed = false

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
            // pages with the Space.
            if let first = pieces.firstIndex(where: { $0 != nil }), let last = pieces.lastIndex(where: { $0 != nil }) {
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

    /// A bar along the page's top or bottom: its rows, each as tall as a
    /// row of chrome.
    struct Bar {
        let region: LayoutRegion
        let rows: [LayoutRow]
        /// The height of the bar's first row, which along the top is the
        /// window's title bar.
        let firstRowHeight: CGFloat

        var height: CGFloat {
            rows.isEmpty ? 0 : firstRowHeight + CGFloat(rows.count - 1) * BrowserLayoutPlan.rowHeight
        }

        /// Whether the bar hides until pointed at. A bar that holds the
        /// window's buttons stays, as the buttons are the window's own and
        /// would go on taking presses unseen.
        @MainActor var hides: Bool {
            region.autoHides && !holdsWindowButtons
        }

        /// How far presses reach the bar from its edge: all of it, unless
        /// it hides until pointed at and is hidden.
        @MainActor func reach(revealed: Bool) -> CGFloat {
            hides && !revealed ? BrowserLayoutPlan.revealStrip : height
        }

        func height(ofRow index: Int) -> CGFloat {
            index == 0 ? firstRowHeight : BrowserLayoutPlan.rowHeight
        }

        /// Whether the bar starts with the window's buttons.
        @MainActor var holdsWindowButtons: Bool {
            BrowserLayoutPlan.startsWithWindowButtons(region.items)
        }

        @MainActor init(region: LayoutRegion, firstRowHeight: CGFloat) {
            self.region = region
            rows = region.items.compactMap(BrowserLayoutPlan.row)
            self.firstRowHeight = firstRowHeight
        }
    }

    // MARK: - Static Variables

    /// The height of a row of chrome in a bar, after a top bar's first.
    nonisolated static let rowHeight: CGFloat = 40
    /// The room between two pieces in a row.
    nonisolated static let gutter: CGFloat = 6
    /// How far each plate, row and card down a side stands in from the
    /// side's edges in the layout editor.
    nonisolated static let editorSideMargin: CGFloat = 4
    /// The narrowest the page gets: the window keeps the sides and this much
    /// between them, and in full screen, where the window can't grow, the
    /// side across from the sidebar gives way to keep it.
    nonisolated static let minimumPageWidth: CGFloat = 320
    /// The strip along the window's edge that shows a bar hidden until
    /// pointed at.
    nonisolated static let revealStrip: CGFloat = 5
    /// The width of one unit of the layout's implicit grid.
    nonisolated static let unit = CGFloat(LayoutPieceKind.unitPoints)

    // MARK: - Variables

    let layout: DeviceLayout
    /// The side the sidebar's card holds: the one with the Space's open
    /// tabs, or the first side open.
    let primary: Side?
    /// The side across the window from the sidebar.
    let secondary: Side?
    let top: Bar?
    let bottom: Bar?

    // MARK: - Initializers

    /// The plan for `layout`, or nil while it follows the person's settings
    /// or a later build wrote it.
    @MainActor init?(_ layout: DeviceLayout?) {
        guard let layout, layout.isCustomized, !layout.isReadOnly else { return nil }
        self.init(editing: layout)
    }

    /// The plan for `layout` whatever it follows, as the layout editor draws
    /// it: today's chrome too is a layout of regions.
    @MainActor init(editing layout: DeviceLayout) {
        self.layout = layout
        let sides = layout.regions.filter { $0.edge.isSide && $0.extent > 0 }.map(Side.init)
        let primary = sides.first { $0.holdsOpenTabs } ?? sides.first
        self.primary = primary
        secondary = sides.first { $0.edge != primary?.edge }
        top = Self.bar(in: layout, edge: .top, firstRowHeight: BrowserPageBarMetrics.topSectionHeight)
        bottom = Self.bar(in: layout, edge: .bottom, firstRowHeight: Self.rowHeight)
    }

    // MARK: - Actions - Window

    /// What the bars and the side across from the sidebar take from the
    /// page. A bar that hides until pointed at takes none of it, and takes
    /// presses only along the edge until it shows.
    @MainActor func stageInsets(revealingTop: Bool, revealingBottom: Bool) -> BrowserShellStageInsets {
        BrowserShellStageInsets(
            top: top.map { $0.hides ? 0 : $0.height } ?? 0,
            bottom: bottom.map { $0.hides ? 0 : $0.height } ?? 0,
            secondaryWidth: secondaryWidth,
            topReach: top.map { $0.reach(revealed: revealingTop) } ?? 0,
            bottomReach: bottom.map { $0.reach(revealed: revealingBottom) } ?? 0,
            pageFloor: pageFloor)
    }

    /// The narrowest the page gets: the layout's floor, or wider where a bar
    /// across it needs more for what its rows keep in view.
    @MainActor var pageFloor: CGFloat {
        let rows = [top, bottom].compactMap { $0 }.flatMap(\.rows)
        let least = rows.map(leastWidth(of:)).max() ?? 0
        return max(Self.minimumPageWidth, least + 2 * (Self.gutter + 2))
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

    /// The narrowest a wide side draws with every row's pieces that never
    /// fold in view; narrower, it draws as a rail.
    @MainActor func leastWideWidth(of side: Side) -> CGFloat {
        let rows = side.region.items.compactMap(Self.row)
        let least = rows.map(leastWidth(of:)).max() ?? 0
        return least + 2 * BrowserSidebarMetrics.layerInset
    }

    /// The least width `row` needs to keep in view what never folds, and the
    /// More button when anything it can do folds.
    @MainActor func leastWidth(of row: LayoutRow) -> CGFloat {
        let pieces = Self.pieces(in: .layoutRow(row))
        let kept = pieces.filter(keepsInView)
        let foldsIntoMenu = pieces.contains { !keepsInView($0) && BrowserLayoutRowOverflow.offers($0.kind) }
        let widths = kept.map(Self.leastWidth(of:)) + (foldsIntoMenu ? [BrowserLayoutRowOverflow.width] : [])
        return widths.reduce(0, +) + CGFloat(max(0, widths.count - 1)) * Self.gutter
    }

    /// The narrowest `piece` draws across a row: a control's own width, a
    /// growing piece's least, or its units' width or least, whichever is less.
    @MainActor static func leastWidth(of piece: LayoutPiece) -> CGFloat {
        if let width = piece.kind.controlWidth { return CGFloat(width) }
        let least = CGFloat(piece.kind.minimumWidth)
        if piece.grows || piece.kind == .flexibleSpace { return least }
        let units = CGFloat(max(1, piece.units))
        return min(least, units * unit + (units - 1) * gutter)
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
        return regions.compactMap { $0 }.contains { region in
            region.items.contains { Self.pieces(in: $0).contains { $0.kind == .siteControls } }
        }
    }

    /// Whether an address field stands where it carries the Site Controls:
    /// in a bar or a wide side. A rail's field is only Open Location.
    @MainActor var placesFieldWithSiteControls: Bool {
        let regions =
            [primary, secondary].compactMap { $0 }.filter { !$0.isRail }.map(\.region)
            + [top, bottom].compactMap { $0?.region }
        return regions.contains { region in
            region.items.contains { Self.pieces(in: $0).contains { $0.kind == .addressField } }
        }
    }

    /// Whether the sidebar's card carries the window's buttons.
    var sidebarCarriesWindowControls: Bool {
        primary?.holdsWindowButtons ?? false
    }

    /// Whether a page's prompts ask in the sidebar: where the sidebar holds
    /// the Site Controls, or the address field with none standing alone.
    @MainActor var sidebarHoldsSiteRoute: Bool {
        guard let primary else { return false }
        let pieces = primary.region.items.flatMap(Self.pieces)
        if showsSiteControlsAlone { return pieces.contains { $0.kind == .siteControls } }
        return pieces.contains { $0.kind == .addressField }
    }

    /// Whether the layout places a piece of `kind` anywhere.
    @MainActor func places(_ kind: LayoutPieceKind) -> Bool {
        layout.regions.contains { region in
            region.items.contains { Self.pieces(in: $0).contains { $0.kind == kind } }
        }
    }

    // MARK: - Actions - Items

    /// Every piece `item` is or holds.
    @MainActor static func pieces(in item: LayoutItem) -> [LayoutPiece] {
        item.visit(with: PieceCollector())
    }

    @MainActor private static func bar(in layout: DeviceLayout, edge: LayoutEdge, firstRowHeight: CGFloat) -> Bar? {
        guard let region = layout.regions.first(where: { $0.edge == edge }), region.extent > 0 else { return nil }
        let bar = Bar(region: region, firstRowHeight: firstRowHeight)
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

    /// A run of a side's items: one item, or widgets standing one after
    /// another, which share one card.
    struct Run: Identifiable {
        let items: [LayoutItem]
        let id: UUID
        /// Whether the run is a stack of widgets.
        let isStack: Bool
    }

    /// `items` in runs, each run of widgets one stack.
    @MainActor static func runs(_ items: [LayoutItem]) -> [Run] {
        var runs: [Run] = []
        var stack: [LayoutItem] = []
        func closeStack() {
            guard let first = stack.first else { return }
            runs.append(Run(items: stack, id: identity(first), isStack: true))
            stack = []
        }
        for item in items {
            if piece(item)?.kind.isConditional == true {
                stack.append(item)
                continue
            }
            closeStack()
            runs.append(Run(items: [item], id: identity(item), isStack: false))
        }
        closeStack()
        return runs
    }

    /// The identity `item` keeps wherever it moves.
    @MainActor static func identity(_ item: LayoutItem) -> UUID {
        item.visit(with: IdentityReader())
    }

    /// `items`, each with its identity.
    @MainActor static func placed(_ items: [LayoutItem]) -> [Placed] {
        items.map { Placed(item: $0, id: identity($0)) }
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
