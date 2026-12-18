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
        /// Whether the piece rests on a plate of its own rather than on the
        /// card of the stack of widgets it stands in.
        let isPlated: Bool
        /// The units the piece may take where it stands, along its row or
        /// down a rail, and whether it may grow there; nil down a wide
        /// side, where the sidebar sizes it.
        let span: LayoutSpan?
        /// The room the piece's row or column spans, which a piece that
        /// grows fills.
        let reach: CGRect
        /// How far one unit's start is from the next along the piece's row
        /// or column, and the room between two units: a column's across a
        /// row, a cell's down a rail.
        var pitch = BrowserLayoutPlan.unit + BrowserLayoutPlan.gutter
        var gap = BrowserLayoutPlan.gutter
    }

    /// Something down a side, as tall as its cells, or growing into what its
    /// side has left.
    private struct Block {
        let items: [LayoutItem]
        let isRow: Bool
        let isStack: Bool
        let height: CGFloat
        let grows: Bool
        /// The least it may shrink to where its side runs short.
        let least: CGFloat
        /// Whether it is a row's band across a wide side, which keeps the
        /// room round its cells itself.
        let isBand: Bool
    }

    // MARK: - Variables

    /// Every piece, in the order the editor draws them.
    private(set) var placements: [Placement] = []
    private(set) var pieces: [UUID: CGRect] = [:]
    private(set) var rows: [UUID: CGRect] = [:]
    /// The card each stack of widgets down a side shares, by its first
    /// widget's identity.
    private(set) var cards: [UUID: CGRect] = [:]
    /// How tall the Space's pinned tabs stand down a wide side, as their
    /// grid lays them out.
    private var pinnedHeight = BrowserLayoutPlan.unit
    /// How far below the middle of their band the rows along the window's
    /// top stand, on the line of the window's own buttons.
    private var titleShift: CGFloat = 0
    /// The room down a side between its pieces, at the person's spacing.
    private var blockGap = BrowserLayoutPlan.sideInset

    // MARK: - Initializers

    init() {}

    /// Where the editor draws `plan`, its regions standing where `frame`
    /// puts them, with the Space's pinned tabs `pinnedHeight` tall down a
    /// wide side, and the rows along the window's top centred on
    /// `titleLine`, the window's buttons' centre, or in their band where the
    /// window shows none, with `blockGap` between the pieces down a side.
    init(
        plan: BrowserLayoutPlan, frame: BrowserLayoutEditorFrame, pinnedHeight: CGFloat? = nil,
        titleLine: CGFloat? = nil, blockGap: CGFloat = BrowserLayoutPlan.sideInset
    ) {
        if let pinnedHeight { self.pinnedHeight = max(BrowserLayoutPlan.unit, pinnedHeight) }
        self.blockGap = blockGap
        titleShift = titleLine.map { $0 - BrowserLayoutPlan.rowHeight / 2 } ?? 0
        for side in [plan.primary, plan.secondary].compactMap({ $0 }) {
            placeSide(side, in: frame.side(side.edge), plan: plan)
        }
        // The bars carry the sidebar's columns across the page.
        let barGrid =
            plan.primary.flatMap { $0.isRail ? nil : BrowserLayoutGrid(width: frame.side($0.edge).width) }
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
        let groups = [shown.head, shown.spaceItems, shown.foot].map { blocks(of: $0, in: shown) }
        let order = groups.flatMap { $0 }
        // A row's band keeps the room round its cells itself; everything
        // else stands a side's inset from what it meets.
        let top = clearsTitle ? BrowserLayoutPlan.rowHeight : order.first?.isBand == true ? 0 : gap
        let bottom = order.last?.isBand == true ? 0 : gap
        let gaps = zip(order, order.dropFirst()).map { $0.isBand || $1.isBand ? 0 : gap }
        let room = rect.height - top - bottom - gaps.reduce(0, +)
        let share = BrowserLayoutColumnShare(
            groups.flatMap { $0 }.map { .init(height: $0.height, least: $0.least, grows: $0.grows) }, in: room)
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
                    isTitleRow: index == 0 && reachesTop && !clearsTitle, reach: reach)
                y += height
                index += 1
            }
        }
    }

    /// `items` down `side` in blocks: rows, pieces, and widgets standing
    /// together, which share one card in a wide side.
    private func blocks(of items: [LayoutItem], in side: BrowserLayoutPlan.Side) -> [Block] {
        BrowserLayoutPlan.runs(items).flatMap { run -> [Block] in
            if run.isStack, !side.isRail {
                let heights = run.items.compactMap(BrowserLayoutPlan.piece).map { columnHeight($0, in: side) }
                let height = heights.reduce(0, +) + CGFloat(max(0, heights.count - 1)) * BrowserLayoutPlan.gutter
                return [
                    Block(
                        items: run.items, isRow: false, isStack: true, height: height, grows: false, least: height,
                        isBand: false)
                ]
            }
            return run.items.map { item in
                if let row = BrowserLayoutPlan.row(item) {
                    let count = max(1, BrowserLayoutPlan.pieces(in: .layoutRow(row)).count)
                    let height = side.isRail ? BrowserLayoutPlan.span(count) : BrowserLayoutPlan.rowHeight
                    return Block(
                        items: [item], isRow: true, isStack: false, height: height, grows: false, least: height,
                        isBand: !side.isRail)
                }
                let piece = BrowserLayoutPlan.piece(item)
                let height = piece.map { columnHeight($0, in: side) } ?? 0
                return Block(
                    items: [item], isRow: false, isStack: false, height: height,
                    grows: piece.map { growsDown($0, in: side) } ?? false,
                    least: piece.map { BrowserLayoutPlan.leastHeight(of: $0, standing: height, inRail: side.isRail) }
                        ?? height,
                    isBand: false)
            }
        }
    }

    /// Places `block` in `band`, the room its side gives it from edge to
    /// edge: a row's cells along its band, a wide side's pieces a side's
    /// inset in from its edges, and a rail's cells in the middle of it.
    private mutating func place(
        _ block: Block, in band: CGRect, side: BrowserLayoutPlan.Side, isTitleRow: Bool, reach: CGRect
    ) {
        let unit = BrowserLayoutPlan.unit
        let railX = band.midX - unit / 2
        let wide = band.insetBy(dx: BrowserLayoutPlan.sideInset, dy: 0)
        if block.isRow, let row = block.items.first.flatMap(BrowserLayoutPlan.row) {
            rows[row.id] = band
            guard side.isRail else {
                // Across the columns the side's width holds.
                let inset = BrowserLayoutGrid.inset
                let cells = CGRect(
                    x: band.minX + inset, y: band.minY + BrowserLayoutPlan.rowInset + (isTitleRow ? titleShift : 0),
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
        if block.isStack {
            var y = band.minY
            for piece in block.items.compactMap(BrowserLayoutPlan.piece) {
                let height = columnHeight(piece, in: side)
                add(
                    piece, form: .column, frame: CGRect(x: wide.minX, y: y, width: wide.width, height: height),
                    reach: reach, isPlated: false)
                y += height + BrowserLayoutPlan.gutter
            }
            if let first = block.items.first { cards[BrowserLayoutPlan.identity(first)] = wide }
            return
        }
        guard let piece = block.items.first.flatMap(BrowserLayoutPlan.piece) else { return }
        if side.isRail {
            add(
                piece, form: .rail, frame: CGRect(x: railX, y: band.minY, width: unit, height: band.height),
                reach: reach)
        } else {
            add(piece, form: .column, frame: wide, reach: reach)
        }
    }

    /// How tall `piece` stands down `side`: its units' cells, the least a
    /// growing piece takes. Down a wide side, the Space's pinned tabs stand
    /// as tall as their grid, and its open tabs take the rest, as the
    /// sidebar draws them.
    private func columnHeight(_ piece: LayoutPiece, in side: BrowserLayoutPlan.Side) -> CGFloat {
        if piece.kind == .addressField, !side.isRail { return BrowserLayoutPlan.fieldHeight }
        if piece.kind.controlUnits != nil || piece.kind == .addressField { return BrowserLayoutPlan.unit }
        if !side.isRail, piece.kind == .pinnedTabs { return pinnedHeight }
        if !side.isRail, piece.kind == .openTabs {
            return BrowserLayoutPlan.span(max(1, Int(piece.kind.side?.minimum ?? 1)))
        }
        return BrowserLayoutPlan.span(max(1, Int(piece.units)))
    }

    private func growsDown(_ piece: LayoutPiece, in side: BrowserLayoutPlan.Side) -> Bool {
        if !side.isRail, piece.kind == .openTabs { return true }
        return piece.kind.controlUnits == nil && (piece.grows || piece.kind == .flexibleSpace)
    }

    // MARK: - Actions - Bars

    /// A bar's rows, each a field tall in its band, those along the
    /// window's top on the line of the window's buttons.
    private mutating func placeBar(_ bar: BrowserLayoutPlan.Bar, in rect: CGRect, grid: BrowserLayoutGrid) {
        let shift = bar.region.edge == .top ? titleShift : 0
        for (index, row) in bar.rows.enumerated() {
            let y =
                rect.minY + BrowserLayoutPlan.rowInset + shift + CGFloat(index)
                * (BrowserLayoutPlan.fieldHeight + BrowserLayoutPlan.rowGap)
            let frame = CGRect(
                x: rect.minX + BrowserLayoutGrid.inset, y: y, width: rect.width - 2 * BrowserLayoutGrid.inset,
                height: BrowserLayoutPlan.fieldHeight)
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
            ? rect.minY + BrowserLayoutPlan.rowInset + titleShift
            : rect.maxY - BrowserLayoutPlan.rowInset - BrowserLayoutPlan.fieldHeight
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
            pieces.map { Self.growsAcross($0) ? CGFloat($0.kind.minimumWidth) : Self.acrossWidth($0, grid: grid) }
                .reduce(0, +) + CGFloat(max(0, pieces.count - 1)) * grid.gap
        }
        for piece in all.reversed() where piece.kind == .flexibleSpace && least(pieces) > rect.width + 0.5 {
            pieces.removeAll { $0.id == piece.id }
        }
        guard !pieces.isEmpty else { return }
        let grows = pieces.map(Self.growsAcross)
        var widths = pieces.map { piece in
            Self.growsAcross(piece) ? CGFloat(piece.kind.minimumWidth) : Self.acrossWidth(piece, grid: grid)
        }
        let gaps = CGFloat(pieces.count - 1) * grid.gap
        let over = widths.reduce(0, +) + gaps - rect.width
        if over > 0 {
            // What each piece sized in units can give before its least width.
            let gives = pieces.indices.map { index -> CGFloat in
                guard !grows[index], pieces[index].kind.controlUnits == nil else { return 0 }
                return max(0, widths[index] - CGFloat(pieces[index].kind.minimumWidth))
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
    private static func acrossWidth(_ piece: LayoutPiece, grid: BrowserLayoutGrid) -> CGFloat {
        if let units = piece.kind.controlUnits { return grid.span(Int(units)) }
        return grid.span(max(1, Int(piece.units)))
    }

    // MARK: - Mutators

    private mutating func add(
        _ piece: LayoutPiece, form: BrowserLayoutPieceForm, frame: CGRect, reach: CGRect, isPlated: Bool = true,
        grid: BrowserLayoutGrid? = nil
    ) {
        // Down a wide side, a piece stands as tall as the sidebar draws it,
        // so it takes no size of its own there.
        let span =
            form == .column
            ? nil : form.isAcross ? (piece.kind.bar ?? piece.kind.side) : (piece.kind.side ?? piece.kind.bar)
        placements.append(
            Placement(
                piece: piece, form: form, frame: frame, isPlated: isPlated, span: span, reach: reach,
                pitch: grid?.pitch ?? BrowserLayoutPlan.unit + BrowserLayoutPlan.gutter,
                gap: grid?.gap ?? BrowserLayoutPlan.gutter))
        pieces[piece.id] = frame
    }
}
