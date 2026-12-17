import SwiftUI

/// Where the layout editor draws each piece of a layout, each row and each
/// card a stack of widgets shares, in the editor's coordinates.
///
/// Everything stands on the grid: a piece takes its units' cells, a control
/// its own, and a piece that grows its share of what its row or column has
/// left, each region keeping its padding all round. The editor lays every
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
        /// down its column, and whether it may grow there.
        let span: LayoutSpan?
        /// The room the piece's row or column spans, which a piece that
        /// grows fills.
        let reach: CGRect
    }

    /// Something down a side, as tall as its cells, or growing into what its
    /// side has left.
    private struct Block {
        let items: [LayoutItem]
        let isRow: Bool
        let isStack: Bool
        let height: CGFloat
        let grows: Bool
    }

    // MARK: - Variables

    /// Every piece, in the order the editor draws them.
    private(set) var placements: [Placement] = []
    private(set) var pieces: [UUID: CGRect] = [:]
    private(set) var rows: [UUID: CGRect] = [:]
    /// The card each stack of widgets down a side shares, by its first
    /// widget's identity.
    private(set) var cards: [UUID: CGRect] = [:]

    // MARK: - Initializers

    init() {}

    /// Where the editor draws `plan`, its regions standing where `frame`
    /// puts them.
    init(plan: BrowserLayoutPlan, frame: BrowserLayoutEditorFrame) {
        for side in [plan.primary, plan.secondary].compactMap({ $0 }) {
            placeSide(side, in: frame.side(side.edge), plan: plan)
        }
        for bar in [plan.top, plan.bottom].compactMap({ $0 }) {
            placeBar(bar, in: frame.rect(of: bar.region.edge))
        }
        for corner in plan.ownCorners where plan.bar(along: corner.corner.bar) != nil {
            placeCorner(corner, in: frame.rect(of: corner.corner))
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
        var content = rect.insetBy(dx: BrowserLayoutPlan.padding, dy: BrowserLayoutPlan.padding)
        // Under the window's title bar, a side that doesn't start with a row
        // of buttons, and a rail, leave that row empty, so the window moves
        // by it.
        if plan.insets(of: shown).top == 0, shown.isRail || !shown.startsWithRow {
            let title = BrowserLayoutPlan.rowHeight + BrowserLayoutPlan.gutter
            content = CGRect(
                x: content.minX, y: content.minY + title, width: content.width, height: content.height - title)
        }
        let groups = [shown.head, shown.spaceItems, shown.foot].map { blocks(of: $0, in: shown) }
        let all = groups.flatMap { $0 }
        let used =
            all.map(\.height).reduce(0, +) + CGFloat(max(0, all.count - 1)) * BrowserLayoutPlan.gutter
        let leftover = max(0, content.height - used)
        let growing = all.filter(\.grows).count
        let share = growing > 0 ? leftover / CGFloat(growing) : 0
        var y = content.minY
        for (index, group) in groups.enumerated() {
            // With nothing growing, what is left stands after the Space's
            // own pieces, so the side's foot keeps to its bottom.
            if index == 2, growing == 0 { y += leftover }
            for block in group {
                let height = block.height + (block.grows ? share : 0)
                place(
                    block, in: CGRect(x: content.minX, y: y, width: content.width, height: height), side: shown,
                    reach: content)
                y += height + BrowserLayoutPlan.gutter
            }
        }
    }

    /// `items` down `side` in blocks: rows, pieces, and widgets standing
    /// together, which share one card in a wide side.
    private func blocks(of items: [LayoutItem], in side: BrowserLayoutPlan.Side) -> [Block] {
        BrowserLayoutPlan.runs(items).flatMap { run -> [Block] in
            if run.isStack, !side.isRail {
                let heights = run.items.compactMap(BrowserLayoutPlan.piece).map(Self.columnHeight)
                let height = heights.reduce(0, +) + CGFloat(max(0, heights.count - 1)) * BrowserLayoutPlan.gutter
                return [Block(items: run.items, isRow: false, isStack: true, height: height, grows: false)]
            }
            return run.items.map { item in
                if let row = BrowserLayoutPlan.row(item) {
                    let count = CGFloat(max(1, BrowserLayoutPlan.pieces(in: .layoutRow(row)).count))
                    let height =
                        side.isRail
                        ? count * BrowserLayoutPlan.unit + (count - 1) * BrowserLayoutPlan.gutter
                        : BrowserLayoutPlan.rowHeight
                    return Block(items: [item], isRow: true, isStack: false, height: height, grows: false)
                }
                let piece = BrowserLayoutPlan.piece(item)
                return Block(
                    items: [item], isRow: false, isStack: false, height: piece.map(Self.columnHeight) ?? 0,
                    grows: piece.map(Self.growsDown) ?? false)
            }
        }
    }

    private mutating func place(_ block: Block, in rect: CGRect, side: BrowserLayoutPlan.Side, reach: CGRect) {
        let unit = BrowserLayoutPlan.unit
        // A rail's cells stand in the middle of it.
        let railX = rect.midX - unit / 2
        if block.isRow, let row = block.items.first.flatMap(BrowserLayoutPlan.row) {
            rows[row.id] = rect
            guard side.isRail else {
                placeRow(row, in: rect, form: .row)
                return
            }
            for (index, piece) in BrowserLayoutPlan.pieces(in: .layoutRow(row)).enumerated() {
                let y = rect.minY + CGFloat(index) * (unit + BrowserLayoutPlan.gutter)
                add(piece, form: .rail, frame: CGRect(x: railX, y: y, width: unit, height: unit), reach: reach)
            }
            return
        }
        if block.isStack {
            var y = rect.minY
            for piece in block.items.compactMap(BrowserLayoutPlan.piece) {
                let height = Self.columnHeight(piece)
                add(
                    piece, form: .column, frame: CGRect(x: rect.minX, y: y, width: rect.width, height: height),
                    reach: reach, isPlated: false)
                y += height + BrowserLayoutPlan.gutter
            }
            if let first = block.items.first { cards[BrowserLayoutPlan.identity(first)] = rect }
            return
        }
        guard let piece = block.items.first.flatMap(BrowserLayoutPlan.piece) else { return }
        if side.isRail {
            add(
                piece, form: .rail, frame: CGRect(x: railX, y: rect.minY, width: unit, height: rect.height),
                reach: reach)
        } else {
            add(piece, form: .column, frame: rect, reach: reach)
        }
    }

    /// How tall `piece` stands down a side: its units' cells, the least a
    /// growing piece takes.
    private static func columnHeight(_ piece: LayoutPiece) -> CGFloat {
        if piece.kind.controlUnits != nil || piece.kind == .addressField { return BrowserLayoutPlan.unit }
        return BrowserLayoutPlan.span(max(1, Int(piece.units)))
    }

    private static func growsDown(_ piece: LayoutPiece) -> Bool {
        piece.kind.controlUnits == nil && (piece.grows || piece.kind == .flexibleSpace)
    }

    // MARK: - Actions - Bars

    private mutating func placeBar(_ bar: BrowserLayoutPlan.Bar, in rect: CGRect) {
        for (index, row) in bar.rows.enumerated() {
            let y =
                rect.minY + BrowserLayoutPlan.padding + CGFloat(index)
                * (BrowserLayoutPlan.unit + BrowserLayoutPlan.gutter)
            let frame = CGRect(
                x: rect.minX + BrowserLayoutPlan.padding, y: y, width: rect.width - 2 * BrowserLayoutPlan.padding,
                height: BrowserLayoutPlan.rowHeight)
            rows[row.id] = frame
            placeRow(row, in: frame, form: .bar)
        }
    }

    /// A corner of its own: its row level with its bar's row nearest the
    /// window's edge.
    private mutating func placeCorner(_ corner: LayoutCornerRegion, in rect: CGRect) {
        let row = BrowserLayoutPlan.row(of: corner)
        let y =
            corner.corner.bar == .top
            ? rect.minY + BrowserLayoutPlan.padding : rect.maxY - BrowserLayoutPlan.padding - BrowserLayoutPlan.unit
        let frame = CGRect(
            x: rect.minX + BrowserLayoutPlan.padding, y: y, width: rect.width - 2 * BrowserLayoutPlan.padding,
            height: BrowserLayoutPlan.rowHeight)
        rows[row.id] = frame
        placeRow(row, in: frame, form: .bar)
    }

    /// `row`'s pieces across `rect`: each its units' cells or its control's,
    /// those that grow sharing what is left, and those sized in units giving
    /// way toward their least width where the row is too short for them.
    private mutating func placeRow(_ row: LayoutRow, in rect: CGRect, form: BrowserLayoutPieceForm) {
        let pieces = BrowserLayoutPlan.pieces(in: .layoutRow(row))
        guard !pieces.isEmpty else { return }
        let grows = pieces.map(Self.growsAcross)
        var widths = pieces.map { piece in
            Self.growsAcross(piece) ? CGFloat(piece.kind.minimumWidth) : Self.acrossWidth(piece)
        }
        let gaps = CGFloat(pieces.count - 1) * BrowserLayoutPlan.gutter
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
        var x = rect.minX
        for (index, piece) in pieces.enumerated() {
            add(
                piece, form: form, frame: CGRect(x: x, y: rect.minY, width: widths[index], height: rect.height),
                reach: rect)
            x += widths[index] + BrowserLayoutPlan.gutter
        }
    }

    private static func growsAcross(_ piece: LayoutPiece) -> Bool {
        piece.kind.controlUnits == nil && (piece.grows || piece.kind == .flexibleSpace)
    }

    /// How wide `piece` stands across a row: a control's cells, or its units'.
    private static func acrossWidth(_ piece: LayoutPiece) -> CGFloat {
        if let units = piece.kind.controlUnits { return BrowserLayoutPlan.span(Int(units)) }
        return BrowserLayoutPlan.span(max(1, Int(piece.units)))
    }

    // MARK: - Mutators

    private mutating func add(
        _ piece: LayoutPiece, form: BrowserLayoutPieceForm, frame: CGRect, reach: CGRect, isPlated: Bool = true
    ) {
        let span = form.isAcross ? (piece.kind.bar ?? piece.kind.side) : (piece.kind.side ?? piece.kind.bar)
        placements.append(
            Placement(piece: piece, form: form, frame: frame, isPlated: isPlated, span: span, reach: reach))
        pieces[piece.id] = frame
    }
}
