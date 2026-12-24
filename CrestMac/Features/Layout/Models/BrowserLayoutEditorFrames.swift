import SwiftUI

/// Where the layout editor draws each piece of a layout, each row and each
/// card a stack of widgets shares, in the editor's coordinates.
///
/// Everything stands on the grid: across a row, a piece takes its units'
/// columns, a control its own, and a piece that grows its share of what its
/// row has left; down a rail or a side, its units' cells. A row's columns
/// keep a side's inset from its region's edges, and a wide side's pieces
/// stand that inset from its edges and each other. The editor lays every
/// piece out here, once per layout, and moves them itself.
@MainActor
struct BrowserLayoutEditorFrames {
    // MARK: - Types

    /// One piece where the editor draws it.
    struct Placement: Equatable {
        let piece: LayoutPiece
        /// How the piece stands there.
        let form: BrowserLayoutPieceForm
        let frame: CGRect
        /// How the piece sizes there, as the core sizes it: the units it may
        /// take, the steps its grabber snaps to, the columns it may take
        /// across a wide side, and the pins it holds.
        let resizing: LayoutResizing
        /// The room the piece's row or column spans, which a piece that
        /// grows fills.
        let reach: CGRect
        /// Down a wide side, the side's columns, the first the piece stands
        /// over counting from zero.
        var grid: BrowserLayoutGrid?
        /// Across a bar or a row, the columns it stands on, which what the
        /// piece draws stands on too; nil anywhere else.
        var line: BrowserLayoutGrid?
        var firstColumn = 0
        /// How many of the side's columns the piece stands over.
        var columnCount = 0
        /// How many rows of a bar the piece's cells stand in: both where it
        /// takes them.
        var lines = 1
        /// Whether the piece stands in one of a bar's two rows.
        var sharesBar = false

        /// The band the piece stands in, whose depth the editor, where no
        /// button takes a press, has no use for.
        var band: BrowserLayoutBand { BrowserLayoutBand(depth: 0, sharesBar: sharesBar) }

        /// The units the piece may take where it stands, along its row, down
        /// a rail, or down a wide side for a piece that may grow there, and
        /// whether it may grow; nil where it draws its own height.
        var span: LayoutSpan? { resizing.span }

        /// Down a wide side, the columns the piece may take across it; nil
        /// where it takes no other width.
        var columns: ClosedRange<Int>? {
            guard let least = resizing.leastColumns, let most = resizing.mostColumns else { return nil }
            return least...most
        }

        /// Down a wide side, the columns the piece's leading edge may stand
        /// at, its trailing edge kept; nil where that edge doesn't move.
        var leadingColumns: ClosedRange<Int>? {
            guard let earliest = resizing.earliestColumn, let latest = resizing.latestColumn else { return nil }
            return earliest...latest
        }

        /// How many pins the piece holds at its size, where it holds the
        /// pinned tabs.
        var pinsHeld: Int? { resizing.pinsHeld }

        /// Whether the piece's edge follows its grabber while it is sized,
        /// each row it crosses showing as far as the edge has reached,
        /// rather than standing at each size it snaps to.
        var followsGrabber: Bool { resizing.followsGrabber }

        /// The piece turned to grow or not. One that stops growing keeps
        /// the size it stands at, in whole units its kind may take, so
        /// nothing round it moves.
        func growing(_ grows: Bool) -> LayoutPiece {
            guard !grows, piece.grows, let span else { return piece.sized(grows: grows) }
            let held = Int(units(in: form.isAcross ? frame.width : frame.height).rounded(.down))
            return piece.sized(units: min(max(held, span.minimum), span.maximum), grows: false)
        }

        /// How long the piece stands along its run at `units`.
        func length(of units: Int) -> CGFloat {
            CGFloat(resizing.margin + Double(units) * resizing.pitch - resizing.gap)
        }

        /// How many units, a part of one included, a run `length` long
        /// holds.
        func units(in length: CGFloat) -> CGFloat {
            (length - CGFloat(resizing.margin) + CGFloat(resizing.gap)) / CGFloat(resizing.pitch)
        }

        /// How many units the piece stands at along its run: its size, or
        /// more where the pins it holds take more, and no more than a Space
        /// has pins for, which its size may ask once its rows hold more.
        var standingUnits: Int {
            let stands = max(Int(piece.units), Int(units(in: form.isAcross ? frame.width : frame.height).rounded()))
            return min(stands, max(Int(span?.maximum ?? .max), 1))
        }

        /// Whether the piece holds the Space's pins, which may stand it
        /// larger than its size.
        var holdsPins: Bool {
            piece.kind.role.holdsPins
        }
    }

    /// A piece whose edge follows its grabber while it is sized: it stands
    /// `length` long down its side, whatever its units hold.
    struct Stretch: Equatable {
        let id: UUID
        let length: CGFloat
    }

    /// Something down a side, as tall as its cells, or growing into what its
    /// side has left.
    private struct Block {
        /// What stands in the block: a row, or the pieces of a line, each
        /// over its columns.
        let places: [BrowserLayoutPlan.Line.Place]
        let isRow: Bool
        let height: CGFloat
        let grows: Bool
        /// The least it may shrink to where its side runs short.
        let least: CGFloat
        /// Whether it is a row's band across a wide side, which keeps the
        /// room round its cells itself.
        let isBand: Bool
        /// Its share of what the side has left beside the other blocks that
        /// grow.
        var weight = 1

        var items: [LayoutItem] { places.map(\.item) }
    }

    // MARK: - Variables

    /// Every piece, in the order the editor draws them.
    private(set) var placements: [Placement] = []
    private(set) var pieces: [UUID: CGRect] = [:]
    private(set) var rows: [UUID: CGRect] = [:]
    /// How tall the Space's pinned tabs stand down a wide side, as their
    /// grid lays them out.
    private var pinnedHeight = BrowserLayoutPlan.unit
    /// How far one row of the pinned tabs' grid starts from the next, and
    /// the room between two, which their piece steps by down a wide side.
    private var pinnedPitch = BrowserLayoutPlan.unit + BrowserLayoutPlan.gutter
    private var pinnedGap = BrowserLayoutPlan.gutter
    /// The piece whose edge follows its grabber, as long as it reaches.
    private var stretch: Stretch?
    /// How many pins the shown Space has, which a piece across a row or
    /// down a rail stands a cell each for, at the least as many as it holds.
    private var pinCount = 0
    /// The most pins any Space has, which no size of the piece holds fewer
    /// than, since every Space's pins stand in it.
    private(set) var mostPins = 0
    /// How many extensions the shown Space has pinned, which their piece
    /// stands a cell each for, at the least as many as it holds.
    private var extensionPins = 0
    /// How many Spaces the window switches between, which a rail's Space
    /// switcher stands a cell each for and a well wraps its rows to.
    private var spaceCount = 0
    /// The window's buttons' centre, which the rows along the window's top
    /// stand on, or nil where the window shows none.
    private var titleLine: CGFloat?
    /// The room down a side between its pieces, at the person's spacing.
    private var blockGap = BrowserLayoutPlan.sideInset
    /// The core, which stands each side's blocks, shares its height between
    /// them, and sizes each piece where it stands.
    private var core: CrestCore?

    // MARK: - Initializers

    init() {}

    /// What the pieces down a side stand by, with nothing placed: the core,
    /// the Space's pinned tabs `pinnedHeight` tall in rows `pinnedRows`
    /// apart, a cell for each of `pinCount` pins and `extensionPins`
    /// extensions, and the window's `spaceCount` Spaces, which a picture of
    /// one piece measures itself by.
    init(
        core: CrestCore, pinnedHeight: CGFloat? = nil, pinnedRows: (tile: CGFloat, spacing: CGFloat)? = nil,
        pinCount: Int = 0, extensionPins: Int = 0, spaceCount: Int = 0
    ) {
        if let pinnedHeight { self.pinnedHeight = max(BrowserLayoutPlan.unit, pinnedHeight) }
        if let pinnedRows {
            pinnedPitch = pinnedRows.tile + pinnedRows.spacing
            pinnedGap = pinnedRows.spacing
        }
        self.core = core
        self.pinCount = pinCount
        self.extensionPins = extensionPins
        self.spaceCount = spaceCount
    }

    /// Where the editor draws `plan`, its regions standing where `frame`
    /// puts them, with the Space's pinned tabs `pinnedHeight` tall down a
    /// wide side, and the rows along the window's top centred on
    /// `titleLine`, the window's buttons' centre, or in their band where the
    /// window shows none, with `blockGap` between the pieces down a side.
    /// The pinned tabs' rows stand `pinnedRows` apart, the tile and the
    /// room after it, and the piece `stretch` names stands as long as it
    /// reaches. The pinned extensions' piece stands a cell for each of
    /// `extensionPins`, at the least, and the Space switcher stands the
    /// window's `spaceCount` Spaces.
    init(
        plan: BrowserLayoutPlan, frame: BrowserLayoutEditorFrame, core: CrestCore, pinnedHeight: CGFloat? = nil,
        pinnedRows: (tile: CGFloat, spacing: CGFloat)? = nil, pinCount: Int = 0, mostPins: Int = 0,
        extensionPins: Int = 0, spaceCount: Int = 0, titleLine: CGFloat? = nil,
        blockGap: CGFloat = BrowserLayoutPlan.sideInset, stretch: Stretch? = nil
    ) {
        self.init(
            core: core, pinnedHeight: pinnedHeight, pinnedRows: pinnedRows, pinCount: pinCount,
            extensionPins: extensionPins, spaceCount: spaceCount)
        self.stretch = stretch
        self.mostPins = max(pinCount, mostPins)
        self.blockGap = blockGap
        self.titleLine = titleLine
        for side in [plan.primary, plan.secondary].compactMap({ $0 }) {
            placeSide(side, in: frame.sideContent(side.edge), plan: plan)
        }
        // The bars carry the sidebar's columns across the page.
        let barGrid =
            plan.primary.flatMap { $0.isRail ? nil : BrowserLayoutGrid(width: frame.sideContent($0.edge).width) }
            ?? .standard
        for bar in [plan.top, plan.bottom].compactMap({ $0 }) {
            placeBar(bar, in: frame.rect(of: bar.region.edge), grid: barGrid)
        }
        for corner in plan.ownCorners where plan.bar(along: corner.corner.bar) != nil {
            placeCorner(corner, in: frame.rect(of: corner.corner), grid: barGrid)
        }
    }

    // MARK: - Actions - Reading

    /// The frame of a side's top-level item: its row's or its piece's.
    func item(_ item: LayoutItem) -> CGRect? {
        if let row = BrowserLayoutPlan.row(item) { return rows[row.id] }
        return BrowserLayoutPlan.piece(item).flatMap { pieces[$0.id] }
    }

    /// The piece drawn at `point`, the smallest where two meet.
    func placement(at point: CGPoint) -> Placement? {
        placements.filter { $0.frame.contains(point) }.min { $0.frame.width < $1.frame.width }
    }

    func placement(of id: UUID) -> Placement? {
        placements.first { $0.piece.id == id }
    }

    /// How tall `piece` stands on its own down a wide side `width` wide, as
    /// the core stands it; nil before the frames know the core.
    func standingHeight(of piece: LayoutPiece, across width: CGFloat) -> CGFloat? {
        blocks(of: [.layoutPiece(piece)], inRail: false, width: width, gap: BrowserLayoutGrid.spacedGap).first?.height
    }

    // MARK: - Actions - Held Buttons

    /// The buttons the address field drawn at `field` holds, as `plan`
    /// names them, each where the field draws it; none where the field is a
    /// rail's button, or its row leaves it only its symbol.
    func heldButtons(of field: Placement, in plan: BrowserLayoutPlan) -> [(held: LayoutHeldButton, frame: CGRect)] {
        guard field.piece.kind.holdsButtons, !field.form.isRail,
            !field.form.isAcross || field.frame.width >= BrowserLayoutPlan.leastWidth(of: field.piece.kind) - 0.5
        else { return [] }
        let held = plan.heldButtons(of: field.piece)
        let buttons = BrowserAddressHeldButtons(
            leading: held.filter(\.leads).map { BrowserAddressHeldButtons.Button(held: $0, showsOnHover: false) },
            trailing: held.filter { !$0.leads }.map { BrowserAddressHeldButtons.Button(held: $0, showsOnHover: false) })
        let frames = buttons.keptFrames(in: field.frame, metrics: .pointer)
        return held.compactMap { button in frames[button.id].map { (button, $0) } }
    }

    /// The button an address field drawn here holds at `point`, as `plan`
    /// names the field's buttons, and the field.
    func heldButton(at point: CGPoint, in plan: BrowserLayoutPlan) -> (field: Placement, held: LayoutHeldButton)? {
        guard let field = placement(at: point),
            let button = heldButtons(of: field, in: plan).first(where: { $0.frame.contains(point) })
        else { return nil }
        return (field, button.held)
    }

    // MARK: - Actions - Groups

    /// The buttons of the group drawn at `group`, each where the group draws
    /// it, as the core places them; none for any other piece.
    func buttons(of group: Placement) -> [(button: LayoutPiece, frame: CGRect)] {
        buttons(
            of: group.piece, form: group.form, in: group.frame, lines: group.lines, sharesBar: group.sharesBar)
    }

    /// The buttons of the group `piece` where it stands in `form` at `frame`,
    /// across `lines` of a bar's rows, one of two where it `sharesBar`.
    func buttons(
        of piece: LayoutPiece, form: BrowserLayoutPieceForm, in frame: CGRect, lines: Int, sharesBar: Bool
    ) -> [(button: LayoutPiece, frame: CGRect)] {
        guard piece.isGroup, !piece.buttons.isEmpty, let columns = piece.controlColumns else { return [] }
        let facts = sizingFacts(
            form: form, grid: BrowserLayoutGrid(piece: frame.width, across: columns), spansRows: lines > 1,
            sharesBar: sharesBar)
        let places = try? core?.query(PlaceActions(piece: piece, facts: facts, hidden: [], band: 0))
        let frames = Dictionary(
            (places?.places ?? []).map { ($0.cellID, $0.frame.rect) }, uniquingKeysWith: { first, _ in first })
        return piece.buttons.compactMap { button in
            frames[button.id].map { (button, $0.offsetBy(dx: frame.minX, dy: frame.minY)) }
        }
    }

    /// The room the buttons of `piece` take in the group drawn at `group`, or
    /// nil where it holds none of them.
    func room(for piece: LayoutPiece, in group: Placement) -> CGRect? {
        let ids = Set((piece.actions?.cells ?? []).map(\.id))
        let frames = buttons(of: group).filter { ids.contains($0.button.id) }.map(\.frame)
        return frames.first.map { frames.dropFirst().reduce($0) { $0.union($1) } }
    }

    /// Where `carried`, a button or a group of them, goes in with the button
    /// or the group `stood`, with the pointer at `point`, as the core aims it
    /// over `frame`, where that draws, having last aimed at `last`. Nil where
    /// it goes beside them, or either is no button.
    func groupTarget(
        for carried: LayoutPiece, in stood: Placement, drawnAt frame: CGRect, at point: CGPoint,
        after last: LayoutTarget?
    ) -> LayoutTarget? {
        core.flatMap {
            LayoutTarget.group(
                with: stood.piece, for: carried, form: stood.form, sharesBar: stood.sharesBar && stood.lines < 2,
                drawnAt: frame, at: point, after: last, asking: $0)
        }
    }

    /// Where a group drawn here draws the button `id`, or nil where none
    /// holds it.
    func button(_ id: UUID) -> CGRect? {
        placements.first { $0.piece.isGroup && $0.piece.includes(id) }
            .flatMap { buttons(of: $0).first { $0.button.id == id }?.frame }
    }

    /// The button of `group` drawn next to its button `id` across it where
    /// `isAcross`, or down it, toward its start when `backwards`; nil at its
    /// end that way.
    func button(beside id: UUID, in group: Placement, backwards: Bool, isAcross: Bool) -> UUID? {
        let buttons = buttons(of: group)
        guard let stood = buttons.first(where: { $0.button.id == id })?.frame else { return nil }
        let beside = buttons.compactMap { button, frame -> (id: UUID, distance: CGFloat)? in
            let (first, last) = backwards ? (frame, stood) : (stood, frame)
            let gap = isAcross ? last.minX - first.maxX : last.minY - first.maxY
            // Less than none where one stands level with the other.
            guard button.id != id, gap > -0.5 else { return nil }
            return (button.id, gap + abs(isAcross ? frame.midY - stood.midY : frame.midX - stood.midX))
        }
        return beside.min { $0.distance < $1.distance }?.id
    }

    /// How tall the buttons `piece` is stand together across a row on
    /// `grid`, one of a bar's two rows where it `sharesBar`, or down a rail.
    func height(
        of piece: LayoutPiece, form: BrowserLayoutPieceForm, grid: BrowserLayoutGrid = .standard,
        sharesBar: Bool = false
    ) -> CGFloat {
        // A plain button stands a cell tall wherever it stands.
        guard piece.isGroup else { return BrowserLayoutPlan.unit }
        let facts = sizingFacts(form: form, grid: grid, spansRows: false, sharesBar: sharesBar)
        let sizing = try? core?.query(MeasureSizing(piece: piece, facts: facts))
        return sizing?.fixedHeight.map { CGFloat($0) } ?? BrowserLayoutPlan.unit
    }

    private func sizingFacts(
        form: BrowserLayoutPieceForm, grid: BrowserLayoutGrid, spansRows: Bool, sharesBar: Bool
    ) -> LayoutSizingFacts {
        LayoutSizingFacts(
            form: form.layoutForm, isHeld: false, grid: grid.facts, spansRows: spansRows, sharesBar: sharesBar,
            inSide: form.isInSide, inEditor: true, pinReach: nil,
            drawing: BrowserLayoutPlan.drawingFacts(spaceCount: spaceCount))
    }

    // MARK: - Actions - Sides

    private mutating func placeSide(_ side: BrowserLayoutPlan.Side, in rect: CGRect, plan: BrowserLayoutPlan) {
        guard rect.width > 0, rect.height > 0 else { return }
        let shown = plan.side(side, drawn: rect.width)
        let inset = BrowserLayoutPlan.sideInset
        let gap = blockGap
        let reachesTop = plan.insets(of: shown).top == 0
        let grid = BrowserLayoutGrid(width: rect.width)
        let groups = [shown.head, shown.spaceItems, shown.foot].map {
            blocks(of: $0, inRail: shown.isRail, width: rect.width, gap: grid.gap)
        }
        let order = groups.flatMap { $0 }
        let around = BrowserLayoutPlan.room(
            around: order.map(\.isBand), down: shown, reachesTop: reachesTop, gap: gap, core: core)
        let top = CGFloat(around.top)
        let bottom = CGFloat(around.bottom)
        let gaps = around.gaps.map { CGFloat($0) }
        let room = rect.height - top - bottom - gaps.reduce(0, +)
        let blocks = groups.flatMap { $0 }.map {
            LayoutBlockMeasure(height: Double($0.height), least: Double($0.least), grows: $0.grows, weight: $0.weight)
        }
        let share = try? core?.query(PlaceColumn(blocks: blocks, room: Double(room)))
        let heights = share?.heights.map { CGFloat($0) } ?? blocks.map { CGFloat($0.height) }
        let reach = CGRect(
            x: rect.minX + (shown.isRail ? 0 : inset), y: rect.minY + top,
            width: rect.width - (shown.isRail ? 0 : 2 * inset), height: max(0, rect.height - top - bottom))
        var y = rect.minY + top
        var index = 0
        for (group, blocks) in groups.enumerated() {
            // With nothing growing, what is left stands after the Space's
            // own pieces, so the side's foot keeps to its bottom.
            if group == 2 { y += CGFloat(share?.leftover ?? 0) }
            for block in blocks {
                if index > 0, gaps.indices.contains(index - 1) { y += gaps[index - 1] }
                let height = heights[index]
                place(
                    block, in: CGRect(x: rect.minX, y: y, width: rect.width, height: height), side: shown,
                    isTitleRow: index == 0 && reachesTop && !around.clearsTitle, reach: reach, grid: grid)
                y += height
                index += 1
            }
        }
    }

    /// `items` down a side, or a rail where `inRail`, in blocks, as the core
    /// stands them: rows, and lines of pieces, those narrower than a wide
    /// side standing side by side over the columns of a side `width` wide
    /// whose columns stand `gap` apart, each as tall as its component
    /// stands there.
    private func blocks(of items: [LayoutItem], inRail: Bool, width: CGFloat, gap: CGFloat) -> [Block] {
        let facts = LayoutColumnFacts(
            columnGap: Double(gap), tabRowPitch: Double(BrowserLayoutPlan.rowPitch(of: .openTabs) ?? 0),
            pinnedHeight: Double(pinnedHeight), tileInset: Double(BrowserLayoutPlan.tileInset),
            widgetsHeight: Double(BrowserLayoutPlan.widgetsHeight), pinCount: pinCount, extensionPins: extensionPins,
            stretchID: stretch?.id, stretchLength: Double(stretch?.length ?? 0), spaceCount: spaceCount)
        let placed = try? core?.query(
            PlaceSideBlocks(items: items, width: Double(width), inRail: inRail, facts: facts))
        let byID: [UUID: LayoutItem] = Dictionary(
            items.map { (BrowserLayoutPlan.identity($0), $0) }, uniquingKeysWith: { first, _ in first })
        return (placed?.blocks ?? []).map { block in
            let places: [BrowserLayoutPlan.Line.Place] = block.places.compactMap { place in
                guard let item = byID[place.itemID] else { return nil }
                return BrowserLayoutPlan.Line.Place(
                    item: item, id: place.itemID, first: place.first, columns: place.columns,
                    height: CGFloat(place.height), grows: place.grows)
            }
            return Block(
                places: places, isRow: block.isRow, height: CGFloat(block.height), grows: block.grows,
                least: CGFloat(block.least), isBand: block.isBand, weight: block.weight)
        }
    }

    /// Places `block` in `band`, the room its side gives it from edge to
    /// edge: a row's cells along its band, a wide side's pieces a side's
    /// inset in from its edges, and a rail's cells in the middle of it.
    private mutating func place(
        _ block: Block, in band: CGRect, side: BrowserLayoutPlan.Side, isTitleRow: Bool, reach: CGRect,
        grid: BrowserLayoutGrid
    ) {
        let unit = BrowserLayoutPlan.unit
        let railX = band.midX - unit / 2
        if block.isRow, let row = block.items.first.flatMap(BrowserLayoutPlan.row) {
            rows[row.id] = band
            guard side.isRail else {
                // Across the columns the side's width holds.
                let inset = BrowserLayoutGrid.inset
                let shift = isTitleRow ? titleShift(inBand: band.height) : 0
                let cells = CGRect(
                    x: band.minX + inset, y: band.minY + BrowserLayoutPlan.rowInset + shift,
                    width: band.width - 2 * inset, height: BrowserLayoutPlan.fieldHeight)
                placeRow(row, in: cells, form: .row, grid: BrowserLayoutGrid(width: band.width))
                return
            }
            var y = band.minY
            for piece in BrowserLayoutPlan.pieces(in: .layoutRow(row)) {
                let height = height(of: piece, form: .rail)
                add(piece, form: .rail, frame: CGRect(x: railX, y: y, width: unit, height: height), reach: reach)
                y += height + BrowserLayoutPlan.gutter
            }
            return
        }
        if side.isRail {
            guard let piece = block.items.first.flatMap(BrowserLayoutPlan.piece) else { return }
            add(
                piece, form: .rail, frame: CGRect(x: railX, y: band.minY, width: unit, height: band.height),
                reach: reach)
            return
        }
        // Each piece over its columns, as tall as the line where it grows
        // and as tall as itself otherwise, or shorter where the side runs
        // short.
        for place in block.places {
            guard let piece = BrowserLayoutPlan.piece(place.item) else { continue }
            let height = place.grows ? band.height : min(band.height, place.height)
            let frame = CGRect(
                x: band.minX + BrowserLayoutGrid.inset + CGFloat(place.first) * grid.pitch, y: band.minY,
                width: grid.span(place.columns), height: height)
            add(piece, form: .column, frame: frame, reach: reach, across: grid, over: place)
        }
    }

    // MARK: - Actions - Bars

    /// How far below the middle of a band `height` tall along the window's
    /// top its row stands, on the line of the window's own buttons.
    private func titleShift(inBand height: CGFloat) -> CGFloat {
        titleLine.map { $0 - height / 2 } ?? 0
    }

    /// A bar's rows, each a field tall in its band, those along the
    /// window's top on the line of the window's buttons.
    private mutating func placeBar(_ bar: BrowserLayoutPlan.Bar, in rect: CGRect, grid: BrowserLayoutGrid) {
        let edge = bar.region.edge
        let shift = edge == .top ? titleShift(inBand: BrowserLayoutPlan.titleBarHeight) : 0
        let top = rect.minY + BrowserLayoutPlan.barRowInset + shift
        let inner = CGRect(
            x: rect.minX + BrowserLayoutGrid.inset, y: top, width: rect.width - 2 * BrowserLayoutGrid.inset,
            height: BrowserLayoutPlan.spanningHeight)
        // The pieces that take both rows stand beside them, at the start
        // and the end, and the rows take what is left between.
        let split = bar.split(bar.rows)
        var start = inner.minX
        let lines = LayoutEdge.maximumBarRows
        let widths = acrossWidths(of: split.leading + split.trailing, grid: grid, lines: lines)
        for piece in split.leading {
            let width = widths[piece.id] ?? grid.span(1)
            add(
                piece, form: .bar, frame: CGRect(x: start, y: top, width: width, height: inner.height), reach: inner,
                grid: grid, lines: lines)
            start += width + grid.gap
        }
        var end = inner.maxX
        for piece in split.trailing.reversed() {
            let width = widths[piece.id] ?? grid.span(1)
            end -= width
            add(
                piece, form: .bar, frame: CGRect(x: end, y: top, width: width, height: inner.height), reach: inner,
                grid: grid, lines: lines)
            end -= grid.gap
        }
        for (index, row) in split.rows.enumerated() {
            let y = top + CGFloat(index) * (BrowserLayoutPlan.fieldHeight + BrowserLayoutPlan.rowGap)
            let frame = CGRect(x: start, y: y, width: max(0, end - start), height: BrowserLayoutPlan.fieldHeight)
            rows[row.id] = frame
            placeRow(row, in: frame, form: .bar, grid: grid, sharesBar: split.rows.count > 1)
        }
    }

    /// A corner of its own: its row level with its bar's row nearest the
    /// window's edge.
    private mutating func placeCorner(_ corner: LayoutCornerRegion, in rect: CGRect, grid: BrowserLayoutGrid) {
        let row = BrowserLayoutPlan.row(of: corner)
        let y =
            corner.corner.bar == .top
            ? rect.minY + BrowserLayoutPlan.barRowInset
                + titleShift(inBand: BrowserLayoutPlan.titleBarHeight)
            : rect.maxY - BrowserLayoutPlan.barRowInset - BrowserLayoutPlan.fieldHeight
        let frame = CGRect(
            x: rect.minX + BrowserLayoutGrid.inset, y: y, width: rect.width - 2 * BrowserLayoutGrid.inset,
            height: BrowserLayoutPlan.fieldHeight)
        rows[row.id] = frame
        placeRow(row, in: frame, form: .bar, grid: grid)
    }

    /// `row`'s pieces across `rect`, on `grid`'s columns, as the core fits
    /// the row: each its units' columns or its control's, those that grow
    /// sharing what is left, and those sized in units giving way toward
    /// their least width where the row is too short for them. Room that
    /// holds nothing gives way first, as the window's rows let it, and
    /// where even every piece's least is too long, each narrows until the
    /// row fits, as the editor keeps every piece in reach.
    private mutating func placeRow(
        _ row: LayoutRow, in rect: CGRect, form: BrowserLayoutPieceForm, grid: BrowserLayoutGrid,
        sharesBar: Bool = false
    ) {
        let pieces = BrowserLayoutPlan.pieces(in: .layoutRow(row))
        let measures =
            (try? core?.query(
                MeasureAcross(
                    pieces: pieces, grid: grid.facts, lines: 1, pinCount: pinCount,
                    extensionPins: extensionPins)))?.measures ?? []
        let placement = try? core?.query(
            PlaceRow(
                row: row, width: Double(rect.width), gap: Double(grid.gap), folds: false, moreWidth: 0,
                keptInView: [], measures: measures, keepsInReach: true))
        let byID = Dictionary(pieces.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for spot in placement?.spots ?? [] where !spot.isHidden && !spot.isFolded {
            guard let piece = byID[spot.componentID] else { continue }
            // A field stands as tall as the row, and anything else, the
            // window's buttons in their two columns too, in its middle.
            let height =
                piece.kind.role.standsAsField
                ? rect.height : height(of: piece, form: form, grid: grid, sharesBar: sharesBar)
            add(
                piece, form: form,
                frame: CGRect(
                    x: rect.minX + CGFloat(spot.x), y: rect.midY - height / 2, width: CGFloat(spot.width),
                    height: height),
                reach: rect, grid: grid, sharesBar: sharesBar)
        }
    }

    /// How wide each of `pieces` stands across a bar on `grid`, their cells
    /// in `lines` of its rows, as the core measures them.
    private func acrossWidths(of pieces: [LayoutPiece], grid: BrowserLayoutGrid, lines: Int) -> [UUID: CGFloat] {
        let measures = try? core?.query(
            MeasureAcross(
                pieces: pieces, grid: grid.facts, lines: lines, pinCount: pinCount,
                extensionPins: extensionPins))
        return Dictionary(
            (measures?.measures ?? []).map { ($0.componentID, CGFloat($0.full)) },
            uniquingKeysWith: { first, _ in first })
    }

    // MARK: - Mutators

    /// Records `piece` standing at `frame`: across `grid`'s columns in a
    /// row, or down a wide side over `place`'s columns of `across`.
    private mutating func add(
        _ piece: LayoutPiece, form: BrowserLayoutPieceForm, frame: CGRect, reach: CGRect,
        grid: BrowserLayoutGrid? = nil, across: BrowserLayoutGrid? = nil,
        over place: BrowserLayoutPlan.Line.Place? = nil, lines: Int = 1, sharesBar: Bool = false
    ) {
        let facts = LayoutResizeFacts(
            form: form.isRail ? .rail : form.isAcross ? .row : .column, inSide: form.isInSide,
            width: Double(frame.width), lines: lines, line: grid.map(\.facts),
            across: across.map(\.facts),
            firstColumn: place?.first ?? 0, mostPins: mostPins, pinCount: pinCount,
            pinnedPitch: Double(pinnedPitch), pinnedGap: Double(pinnedGap),
            tabRowPitch: Double(BrowserLayoutPlan.rowPitch(of: .openTabs) ?? 0), pinRows: .current)
        let resizing =
            (try? core?.query(MeasureResizing(piece: piece, facts: facts)))
            ?? LayoutResizing(
                span: nil, pitch: Double(BrowserLayoutPlan.unit + BrowserLayoutPlan.gutter),
                gap: Double(BrowserLayoutPlan.gutter), margin: 0, leastColumns: nil, mostColumns: nil,
                earliestColumn: nil, latestColumn: nil, followsGrabber: false, pinsHeld: nil)
        placements.append(
            Placement(
                piece: piece, form: form, frame: frame, resizing: resizing, reach: reach, grid: across,
                line: form.isAcross ? grid : nil, firstColumn: place?.first ?? 0, columnCount: place?.columns ?? 0,
                lines: lines, sharesBar: sharesBar))
        pieces[piece.id] = frame
    }
}
