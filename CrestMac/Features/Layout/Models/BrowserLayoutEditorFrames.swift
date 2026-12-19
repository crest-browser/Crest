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
        /// The units the piece may take where it stands, along its row, down
        /// a rail, or down a wide side for a piece that may grow there, and
        /// whether it may grow; nil where it draws its own height.
        let span: LayoutSpan?
        /// The room the piece's row or column spans, which a piece that
        /// grows fills.
        let reach: CGRect
        /// How far one unit's start is from the next along the piece's row
        /// or column, and the room between two units: a column's across a
        /// row, a cell's down a rail.
        var pitch = BrowserLayoutPlan.unit + BrowserLayoutPlan.gutter
        var gap = BrowserLayoutPlan.gutter
        /// The room the piece's plate keeps round its units along its run:
        /// down a wide side, the pinned tabs' plate holds their grid in
        /// from its ends.
        var margin: CGFloat = 0
        /// Down a wide side, the columns the piece may take across it, and
        /// the side's columns, the first it stands over counting from
        /// zero; nil where it takes no other width.
        var columns: ClosedRange<Int>?
        var grid: BrowserLayoutGrid?
        /// Across a bar or a row, the columns it stands on, which what the
        /// piece draws stands on too; nil anywhere else.
        var line: BrowserLayoutGrid?
        var firstColumn = 0
        /// How many of the side's columns the piece stands over.
        var columnCount = 0

        /// How many pins the piece holds at its size, where it is the
        /// pinned tabs: a cell each along a line, and down a wide side as
        /// many rows of its grid as it takes, up to the most a Space pins.
        @MainActor var pinsHeld: Int? {
            guard piece.kind == .pinnedTabs else { return nil }
            let cells =
                form == .column
                ? BrowserLayoutEditorFrames.pinsPerRow(width: frame.width) * Int(piece.units) : Int(piece.units)
            return min(cells, TabPlacement.pinnedCapacity)
        }

        /// Whether the piece's edge follows its grabber while it is sized,
        /// each row it crosses showing as far as the edge has reached,
        /// rather than standing at each size it snaps to: the pinned tabs
        /// down a wide side, whose rows of pins stand far taller than a
        /// unit.
        var followsGrabber: Bool {
            form == .column && BrowserLayoutPlan.spreadsOverRows(piece.kind)
        }

        /// How long the piece stands along its run at `units`.
        func length(of units: Int) -> CGFloat {
            margin + CGFloat(units) * pitch - gap
        }

        /// How many units, a part of one included, a run `length` long
        /// holds.
        func units(in length: CGFloat) -> CGFloat {
            (length - margin + gap) / pitch
        }

        /// How many units the piece stands at along its run: its size, or
        /// more where the pins it holds take more.
        var standingUnits: Int {
            max(Int(piece.units), Int(units(in: form.isAcross ? frame.width : frame.height).rounded()))
        }

        /// Whether the piece holds the Space's pins, which may stand it
        /// larger than its size.
        var holdsPins: Bool {
            piece.kind == .pinnedTabs || piece.kind == .pinnedExtensions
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
        /// Whether it is the pinned extensions' strip, which keeps the room
        /// below itself.
        var isExtensionStrip = false

        var items: [LayoutItem] { places.map(\.item) }
        /// Whether it keeps the room round itself, as a row's band and the
        /// strip do.
        var keepsRoom: Bool { isBand || isExtensionStrip }
    }

    // MARK: - Variables

    /// Every piece, in the order the editor draws them.
    private(set) var placements: [Placement] = []
    private(set) var pieces: [UUID: CGRect] = [:]
    private(set) var rows: [UUID: CGRect] = [:]
    /// Where the pinned extensions' strip stands above the Space's pieces,
    /// across its side, where the layout places no piece of theirs; or, where
    /// no wide side holds it, where they end a bar's first row.
    private(set) var extensionStrip: CGRect?
    /// The columns of the bar's row the pinned extensions end, nil where
    /// their strip heads a side.
    private(set) var extensionStripLine: BrowserLayoutGrid?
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
    /// How tall the pinned extensions' strip stands, or nil where the
    /// window's engine shows none.
    private var extensionStripHeight: CGFloat?
    /// The window's buttons' centre, which the rows along the window's top
    /// stand on, or nil where the window shows none.
    private var titleLine: CGFloat?
    /// The room down a side between its pieces, at the person's spacing.
    private var blockGap = BrowserLayoutPlan.sideInset

    // MARK: - Initializers

    init() {}

    /// Where the editor draws `plan`, its regions standing where `frame`
    /// puts them, with the Space's pinned tabs `pinnedHeight` tall down a
    /// wide side, and the rows along the window's top centred on
    /// `titleLine`, the window's buttons' centre, or in their band where the
    /// window shows none, with `blockGap` between the pieces down a side.
    /// The pinned tabs' rows stand `pinnedRows` apart, the tile and the
    /// room after it, and the piece `stretch` names stands as long as it
    /// reaches. Where the layout places no pinned extensions, their strip
    /// stands `extensionStrip` tall above the Space's pieces.
    init(
        plan: BrowserLayoutPlan, frame: BrowserLayoutEditorFrame, pinnedHeight: CGFloat? = nil,
        pinnedRows: (tile: CGFloat, spacing: CGFloat)? = nil, pinCount: Int = 0, mostPins: Int = 0,
        extensionPins: Int = 0, extensionStrip: CGFloat? = nil, titleLine: CGFloat? = nil,
        blockGap: CGFloat = BrowserLayoutPlan.sideInset, stretch: Stretch? = nil
    ) {
        if let pinnedHeight { self.pinnedHeight = max(BrowserLayoutPlan.unit, pinnedHeight) }
        if let pinnedRows {
            pinnedPitch = pinnedRows.tile + pinnedRows.spacing
            pinnedGap = pinnedRows.spacing
        }
        self.stretch = stretch
        self.pinCount = pinCount
        self.mostPins = max(pinCount, mostPins)
        self.extensionPins = extensionPins
        extensionStripHeight = extensionStrip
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

    // MARK: - Actions - Sides

    private mutating func placeSide(_ side: BrowserLayoutPlan.Side, in rect: CGRect, plan: BrowserLayoutPlan) {
        guard rect.width > 0, rect.height > 0 else { return }
        // A wide side given too little room for its rows draws as a rail.
        let shown =
            !side.isRail && rect.width < plan.leastWideWidth(of: side) - 0.5 ? side.narrowed : side
        let inset = BrowserLayoutPlan.sideInset
        let gap = blockGap
        let reachesTop = plan.insets(of: shown).top == 0
        // Under the window's title bar, a side that doesn't start with a row
        // of buttons, and a rail, leave that row's band empty, so the window
        // moves by it.
        let clearsTitle = reachesTop && (shown.isRail || !shown.startsWithRow)
        let grid = BrowserLayoutGrid(width: rect.width)
        var groups = [shown.head, shown.spaceItems, shown.foot].map { blocks(of: $0, in: shown, grid: grid) }
        // The pinned extensions' strip heads the Space's pieces where the
        // layout places none of theirs, as the window draws it.
        if let height = extensionStripHeight, !shown.isRail, !shown.spaceItems.isEmpty,
            plan.extensionStripSide?.region.edge == side.region.edge
        {
            groups[1].insert(
                Block(
                    places: [], isRow: false, height: height, grows: false, least: height, isBand: false,
                    isExtensionStrip: true), at: 0)
        }
        let order = groups.flatMap { $0 }
        // A row's band and the pinned extensions' strip keep the room round
        // themselves, the strip as the Space's page does; everything else
        // stands a side's inset from what it meets.
        let top = clearsTitle ? BrowserLayoutPlan.rowHeight : order.first?.keepsRoom == true ? 0 : gap
        let bottom = order.last?.isBand == true ? 0 : gap
        let gaps = zip(order, order.dropFirst()).map { $0.keepsRoom || $1.keepsRoom ? 0 : gap }
        let room = rect.height - top - bottom - gaps.reduce(0, +)
        let share = BrowserLayoutColumnShare(
            groups.flatMap { $0 }.map { .init(height: $0.height, least: $0.least, grows: $0.grows, weight: $0.weight) },
            in: room)
        let reach = CGRect(
            x: rect.minX + (shown.isRail ? 0 : inset), y: rect.minY + top,
            width: rect.width - (shown.isRail ? 0 : 2 * inset), height: max(0, rect.height - top - bottom))
        var y = rect.minY + top
        var index = 0
        for (group, blocks) in groups.enumerated() {
            // With nothing growing, what is left stands after the Space's
            // own pieces, so the side's foot keeps to its bottom.
            if group == 2 { y += share.leftover }
            for block in blocks {
                if index > 0 { y += gaps[index - 1] }
                let height = share.heights[index]
                place(
                    block, in: CGRect(x: rect.minX, y: y, width: rect.width, height: height), side: shown,
                    isTitleRow: index == 0 && reachesTop && !clearsTitle, reach: reach, grid: grid)
                y += height
                index += 1
            }
        }
    }

    /// `items` down `side` in blocks: rows, and lines of pieces, those
    /// narrower than a wide side standing side by side over `grid`'s
    /// columns. A line is as tall as its tallest piece, grows where one of
    /// them does, and shrinks no shorter than the least any of them takes.
    private func blocks(of items: [LayoutItem], in side: BrowserLayoutPlan.Side, grid: BrowserLayoutGrid) -> [Block] {
        let lines =
            side.isRail
            ? BrowserLayoutPlan.placed(items).map {
                BrowserLayoutPlan.Line(places: [.init(item: $0.item, id: $0.id, first: 0, columns: grid.count)])
            }
            : BrowserLayoutPlan.lines(of: items, columns: grid.count)
        return lines.map { line in
            if let row = BrowserLayoutPlan.row(line.places[0].item) {
                let count = max(1, BrowserLayoutPlan.pieces(in: .layoutRow(row)).count)
                let height = side.isRail ? BrowserLayoutPlan.span(count) : BrowserLayoutPlan.rowHeight
                return Block(
                    places: line.places, isRow: true, height: height, grows: false, least: height,
                    isBand: !side.isRail)
            }
            let placed = line.places.compactMap { place in
                BrowserLayoutPlan.piece(place.item).map { (piece: $0, columns: place.columns) }
            }
            let pieces = placed.map(\.piece)
            let heights = placed.map { columnHeight($0.piece, in: side, columns: $0.columns) }
            let height = heights.max() ?? 0
            let least = zip(pieces, heights).map {
                BrowserLayoutPlan.leastHeight(of: $0, standing: $1, inRail: side.isRail)
            }
            return Block(
                places: line.places, isRow: false, height: height,
                grows: pieces.contains { growsDown($0, in: side) }, least: least.max() ?? height, isBand: false,
                weight: BrowserLayoutPlan.weight(of: line.places.map(\.item)))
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
        if block.isExtensionStrip {
            extensionStrip = band
            return
        }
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
            for (index, piece) in BrowserLayoutPlan.pieces(in: .layoutRow(row)).enumerated() {
                let y = band.minY + CGFloat(index) * (unit + BrowserLayoutPlan.gutter)
                add(piece, form: .rail, frame: CGRect(x: railX, y: y, width: unit, height: unit), reach: reach)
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
            let height =
                growsDown(piece, in: side)
                ? band.height : min(band.height, columnHeight(piece, in: side, columns: place.columns))
            let frame = CGRect(
                x: band.minX + BrowserLayoutGrid.inset + CGFloat(place.first) * grid.pitch, y: band.minY,
                width: grid.span(place.columns), height: height)
            add(piece, form: .column, frame: frame, reach: reach, across: grid, over: place)
        }
    }

    /// How tall `piece` stands down `side`: its units' cells, the least a
    /// growing piece takes. Down a wide side, the Space's pinned tabs stand
    /// as tall as their grid, and its open tabs take the rest, as the
    /// sidebar draws them.
    private func columnHeight(_ piece: LayoutPiece, in side: BrowserLayoutPlan.Side, columns: Int) -> CGFloat {
        if let stretch, stretch.id == piece.id { return stretch.length }
        if !side.isRail, let height = BrowserLayoutPlan.rowsHeight(of: piece) { return height }
        if piece.kind == .addressField, !side.isRail { return BrowserLayoutPlan.fieldHeight }
        if piece.kind.controlUnits != nil || piece.kind == .addressField { return BrowserLayoutPlan.unit }
        // The plate under the pinned tabs holds their grid in from its edge.
        if !side.isRail, piece.kind == .pinnedTabs { return pinnedHeight + 2 * BrowserLayoutPlan.tileInset }
        if !side.isRail, piece.kind == .widgets { return BrowserLayoutPlan.widgetsHeight }
        // Rows of extension cells stand the columns' spacing apart, as the
        // cells beside each other do: as many as the piece holds, or as its
        // pins fill, a cell each.
        if !side.isRail, piece.kind == .pinnedExtensions {
            let perRow = max(1, columns)
            let rows = max(1, Int(piece.units), (extensionPins + perRow - 1) / perRow)
            return CGFloat(rows) * BrowserLayoutPlan.unit + CGFloat(rows - 1) * BrowserLayoutGrid.spacedGap
        }
        if side.isRail, piece.kind == .pinnedExtensions {
            return BrowserLayoutPlan.span(max(1, Int(piece.units), extensionPins))
        }
        if !side.isRail, piece.kind == .openTabs {
            return BrowserLayoutPlan.span(max(1, Int(piece.kind.side?.minimum ?? 1)))
        }
        if side.isRail, piece.kind == .pinnedTabs {
            return BrowserLayoutPlan.span(min(max(1, Int(piece.units), pinCount), BrowserLayoutPinStrip.railShows))
        }
        return BrowserLayoutPlan.span(max(1, Int(piece.units)))
    }

    /// Whether `piece` grows down `side`: down a wide side as it is set to,
    /// and down a rail as a flexible space always does.
    private func growsDown(_ piece: LayoutPiece, in side: BrowserLayoutPlan.Side) -> Bool {
        if !side.isRail { return BrowserLayoutPlan.growsDownSide(piece) }
        return piece.kind.controlUnits == nil && (piece.grows || piece.kind == .flexibleSpace)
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
        for piece in split.leading {
            let width = acrossWidth(piece, grid: grid)
            add(piece, form: .bar, frame: CGRect(x: start, y: top, width: width, height: inner.height), reach: inner)
            start += width + grid.gap
        }
        var end = inner.maxX
        for piece in split.trailing.reversed() {
            let width = acrossWidth(piece, grid: grid)
            end -= width
            add(piece, form: .bar, frame: CGRect(x: end, y: top, width: width, height: inner.height), reach: inner)
            end -= grid.gap
        }
        for (index, row) in split.rows.enumerated() {
            let y = top + CGFloat(index) * (BrowserLayoutPlan.fieldHeight + BrowserLayoutPlan.rowGap)
            let frame = CGRect(x: start, y: y, width: max(0, end - start), height: BrowserLayoutPlan.fieldHeight)
            rows[row.id] = frame
            placeRow(row, in: frame, form: .bar, grid: grid)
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

    /// `row`'s pieces across `rect`, on `grid`'s columns: each its units'
    /// columns or its control's, those that grow sharing what is left, and
    /// those sized in units giving way toward their least width where the
    /// row is too short for them. Room that holds nothing gives way first,
    /// as the window's rows let it.
    private mutating func placeRow(
        _ row: LayoutRow, in rect: CGRect, form: BrowserLayoutPieceForm, grid: BrowserLayoutGrid
    ) {
        let all = BrowserLayoutPlan.pieces(in: .layoutRow(row))
        var pieces = all
        func least(_ pieces: [LayoutPiece]) -> CGFloat {
            pieces.map { Self.growsAcross($0) ? BrowserLayoutPlan.leastWidth(of: $0) : acrossWidth($0, grid: grid) }
                .reduce(0, +) + CGFloat(max(0, pieces.count - 1)) * grid.gap
        }
        for piece in all.reversed() where piece.kind == .flexibleSpace && least(pieces) > rect.width + 0.5 {
            pieces.removeAll { $0.id == piece.id }
        }
        guard !pieces.isEmpty else { return }
        let grows = pieces.map(Self.growsAcross)
        var widths = pieces.map { piece in
            Self.growsAcross(piece) ? BrowserLayoutPlan.leastWidth(of: piece) : acrossWidth(piece, grid: grid)
        }
        let gaps = CGFloat(pieces.count - 1) * grid.gap
        let over = widths.reduce(0, +) + gaps - rect.width
        if over > 0 {
            // What each piece sized in units can give before its least width.
            let gives = pieces.indices.map { index -> CGFloat in
                guard !grows[index], pieces[index].kind.controlUnits == nil else { return 0 }
                return max(0, widths[index] - BrowserLayoutPlan.leastWidth(of: pieces[index]))
            }
            let total = gives.reduce(0, +)
            if total > 0 {
                let ratio = min(1, over / total)
                for index in pieces.indices { widths[index] -= gives[index] * ratio }
            }
        }
        let growing = grows.filter { $0 }.count
        if growing > 0 {
            let left = rect.width - gaps - pieces.indices.filter { !grows[$0] }.map { widths[$0] }.reduce(0, +)
            for index in pieces.indices where grows[index] {
                widths[index] = max(widths[index], left / CGFloat(growing))
            }
        }
        Self.keep(&widths, of: pieces, within: rect.width - gaps)
        var x = rect.minX
        for (index, piece) in pieces.enumerated() {
            add(
                piece, form: form, frame: Self.cell(of: piece, at: x, width: widths[index], in: rect), reach: rect,
                grid: grid)
            x += widths[index] + grid.gap
        }
    }

    /// Keeps a row's `widths` within `room` where it holds more than fits
    /// even at every piece's least, as the window folds pieces away and the
    /// editor, which keeps every piece in reach, can't: each piece that
    /// isn't a control gives way to a cell, in proportion to what it may
    /// give, then every piece evenly.
    private static func keep(_ widths: inout [CGFloat], of pieces: [LayoutPiece], within room: CGFloat) {
        var over = widths.reduce(0, +) - room
        guard over > 0.5 else { return }
        let gives = pieces.indices.map { index -> CGFloat in
            pieces[index].kind.controlUnits == nil ? max(0, widths[index] - BrowserLayoutPlan.unit) : 0
        }
        let total = gives.reduce(0, +)
        if total > 0 {
            let ratio = min(1, over / total)
            for index in widths.indices { widths[index] -= gives[index] * ratio }
            over -= total * ratio
        }
        guard over > 0.5 else { return }
        let scale = max(0, room) / max(1, widths.reduce(0, +))
        for index in widths.indices { widths[index] *= scale }
    }

    /// Where `piece` stands in the room `width` wide at `x` its row gives it:
    /// a field as tall as the row, and anything else, the window's buttons
    /// in their two columns too, a plate tall in its middle.
    private static func cell(of piece: LayoutPiece, at x: CGFloat, width: CGFloat, in rect: CGRect) -> CGRect {
        let unit = BrowserLayoutPlan.unit
        let height = BrowserLayoutPlan.standsAsField(piece.kind) ? rect.height : unit
        return CGRect(x: x, y: rect.midY - height / 2, width: width, height: height)
    }

    private static func growsAcross(_ piece: LayoutPiece) -> Bool {
        piece.kind.controlUnits == nil && (piece.grows || piece.kind == .flexibleSpace)
    }

    /// How wide `piece` stands across a row on `grid`: a control's columns,
    /// or its units'.
    private func acrossWidth(_ piece: LayoutPiece, grid: BrowserLayoutGrid) -> CGFloat {
        if let units = piece.kind.controlUnits { return grid.span(Int(units)) }
        return grid.span(max(1, Int(piece.units), pinCells(of: piece)))
    }

    /// The cells the pinned tabs or extensions take past what their piece
    /// holds, a cell each, where pins outrun it; none for any other piece.
    private func pinCells(of piece: LayoutPiece) -> Int {
        piece.kind == .pinnedTabs ? pinCount : piece.kind == .pinnedExtensions ? extensionPins : 0
    }

    /// How many pins a row of the grid holds in a piece `width` wide down a
    /// wide side, its plate holding the grid in from its edges.
    static func pinsPerRow(width: CGFloat) -> Int {
        let grid = BrowserPinnedTabReorderLayout(ids: [])
            .applyingPreferences(width: max(0, width - 2 * BrowserLayoutPlan.tileInset), touch: false)
        return max(1, grid.rowCapacity)
    }

    /// `span` held to the shown Space's pins where `piece` is the pinned
    /// tabs or extensions: no size holds fewer than there are, in cells
    /// across a row or down a rail, or down a wide side in rows of the
    /// tabs' grid `width` wide, or of the extensions' `columns`.
    private func holdingPins(
        _ span: LayoutSpan?, of piece: LayoutPiece, form: BrowserLayoutPieceForm, width: CGFloat, columns: Int
    ) -> LayoutSpan? {
        let held = piece.kind == .pinnedTabs ? mostPins : piece.kind == .pinnedExtensions ? extensionPins : 0
        guard held > 0, let span else { return span }
        var least = held
        if form == .column {
            // The pinned tabs' grid sets its own rows; extensions stand one
            // to a column.
            let perRow = piece.kind == .pinnedTabs ? Self.pinsPerRow(width: width) : max(1, columns)
            least = (held + perRow - 1) / perRow
        }
        let minimum = min(max(span.minimum, least), span.maximum)
        return LayoutSpan(
            minimum: minimum, standard: max(span.standard, minimum), maximum: span.maximum, grows: span.grows)
    }

    // MARK: - Mutators

    /// Records `piece` standing at `frame`: across `grid`'s columns in a
    /// row, or down a wide side over `place`'s columns of `across`.
    private mutating func add(
        _ piece: LayoutPiece, form: BrowserLayoutPieceForm, frame: CGRect, reach: CGRect,
        grid: BrowserLayoutGrid? = nil, across: BrowserLayoutGrid? = nil,
        over place: BrowserLayoutPlan.Line.Place? = nil
    ) {
        // The pinned extensions ending a bar stand in for a piece, which the
        // editor neither picks nor moves.
        if piece.id == BrowserLayoutPlan.standInExtensions.id {
            extensionStrip = frame
            extensionStripLine = grid
            return
        }
        // Down a wide side, a piece takes rows where it may grow there or
        // spreads what it holds over them; anything else stands as tall as
        // the sidebar draws it.
        let span = holdingPins(
            form == .column
                ? (piece.kind.side?.grows == true || BrowserLayoutPlan.spreadsOverRows(piece.kind)
                    || piece.kind == .pinnedExtensions
                    ? piece.kind.side : nil)
                : form.isAcross ? (piece.kind.bar ?? piece.kind.side) : (piece.kind.rail ?? piece.kind.bar),
            of: piece, form: form, width: frame.width, columns: place?.columns ?? 0
        ).map { span in
            // Along a side's row, a piece reaches no further than the side's
            // columns.
            guard form.isAcross, form.isInSide, let grid else { return span }
            let most = max(1, grid.count)
            let least = min(span.minimum, most)
            return LayoutSpan(
                minimum: least, standard: min(max(span.standard, least), most), maximum: min(span.maximum, most),
                grows: span.grows)
        }
        // Across a wide side, a piece narrows to the fewest columns its kind
        // takes and widens to the side's end.
        var columns: ClosedRange<Int>?
        if let across, let place, piece.kind.sideColumns > 0 {
            let most = across.count - place.first
            let least = BrowserLayoutPlan.leastSideColumns(of: piece)
            if most > least { columns = least...most }
        }
        // Down a wide side, the pinned tabs step a row of their grid at a
        // time, their plate holding the grid in from its ends.
        let stepsByRows = form == .column && BrowserLayoutPlan.spreadsOverRows(piece.kind)
        // Rows of extension cells stand the columns' spacing apart.
        let cellRows = form == .column && piece.kind == .pinnedExtensions ? across : nil
        placements.append(
            Placement(
                piece: piece, form: form, frame: frame, span: span, reach: reach,
                pitch: stepsByRows
                    ? pinnedPitch
                    : cellRows.map { BrowserLayoutPlan.unit + $0.gap } ?? grid?.pitch ?? BrowserLayoutPlan.unit
                        + BrowserLayoutPlan.gutter,
                gap: stepsByRows ? pinnedGap : cellRows?.gap ?? grid?.gap ?? BrowserLayoutPlan.gutter,
                margin: stepsByRows ? 2 * BrowserLayoutPlan.tileInset : 0, columns: columns, grid: across,
                line: form.isAcross ? grid : nil, firstColumn: place?.first ?? 0, columnCount: place?.columns ?? 0))
        pieces[piece.id] = frame
    }
}
