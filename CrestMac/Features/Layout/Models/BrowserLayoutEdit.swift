import SwiftUI

/// The editor's changes to a layout, each a whole new candidate the core
/// checks: a piece moved, taken out, resized, or an edge widened or hidden.
/// Nothing here decides what is legal; the core does.
@MainActor
enum BrowserLayoutEdit {
    // MARK: - Types

    /// Where a piece stands: its place in the run that holds it, a row, a
    /// side's column or a corner, which way that run lies, and the target
    /// that puts a piece at another place in it.
    struct Place {
        let piece: LayoutPiece
        /// What holds it: a side, a bar or a corner.
        let holder: LocalizedStringResource
        let index: Int
        let count: Int
        let isAcross: Bool
        let target: (Int) -> BrowserLayoutEditorSession.Target
        /// The pieces it stands among: its corner's, its row's, or those
        /// down its side or across its bar, itself included.
        let among: [LayoutPiece]
    }

    // MARK: - Actions - Reading

    /// Every piece of `layout` in the order the eye reads the window: the
    /// top corners and bar, the sides, then the bottom bar and corners.
    static func readingOrder(of layout: DeviceLayout) -> [LayoutPiece] {
        func pieces(in items: [LayoutItem]) -> [LayoutPiece] {
            items.flatMap { item in
                BrowserLayoutPlan.row(item).map { pieces(in: $0.items) } ?? BrowserLayoutPlan.piece(item).map { [$0] }
                    ?? []
            }
        }
        func corner(_ corner: LayoutCorner) -> [LayoutPiece] {
            pieces(in: layout.corners.first { $0.corner == corner }?.items ?? [])
        }
        func region(_ edge: LayoutEdge) -> [LayoutPiece] {
            pieces(in: layout.regions.first { $0.edge == edge }?.items ?? [])
        }
        return corner(.topLeading) + corner(.topTrailing) + region(.top) + region(.leading) + region(.trailing)
            + region(.bottom) + corner(.bottomLeading) + corner(.bottomTrailing)
    }

    /// Where the piece `id` stands in `layout`, or nil where it doesn't.
    static func place(of id: UUID, in layout: DeviceLayout) -> Place? {
        for held in layout.corners {
            let pieces = held.items.compactMap(BrowserLayoutPlan.piece)
            if let index = pieces.firstIndex(where: { $0.id == id }) {
                return Place(
                    piece: pieces[index], holder: held.corner.title, index: index, count: pieces.count,
                    isAcross: true, target: { .corner(held.corner, index: $0) }, among: pieces)
            }
        }
        for region in layout.regions {
            for (index, item) in region.items.enumerated() {
                if let piece = BrowserLayoutPlan.piece(item), piece.id == id {
                    return Place(
                        piece: piece, holder: region.edge.title, index: index, count: region.items.count,
                        isAcross: !region.edge.isSide, target: { .column(region.edge, index: $0) },
                        among: region.items.compactMap(BrowserLayoutPlan.piece))
                }
                guard let row = BrowserLayoutPlan.row(item) else { continue }
                let pieces = row.items.compactMap(BrowserLayoutPlan.piece)
                if let inner = pieces.firstIndex(where: { $0.id == id }) {
                    return Place(
                        piece: pieces[inner], holder: region.edge.title, index: inner, count: pieces.count,
                        isAcross: true, target: { .row(region.edge, rowID: row.id, index: $0) }, among: pieces)
                }
            }
        }
        return nil
    }

    // MARK: - Actions - Moving

    /// `layout` with `piece` taken from wherever it stands and put at
    /// `target`, sized as it starts there.
    static func moving(_ piece: LayoutPiece, to target: BrowserLayoutEditorSession.Target, in layout: DeviceLayout)
        -> DeviceLayout
    {
        let cells = cells(heldBy: piece, in: layout)
        var layout = removing(piece.id, from: layout).layout
        if case .corner(let corner, let index) = target {
            return placing(piece, inCorner: corner, at: index, in: layout, cells: cells)
        }
        guard let edge = target.edge else { return layout }
        let isColumn: Bool
        if case .column = target { isColumn = true } else { isColumn = false }
        let placed = fitted(
            piece, inSideColumn: isColumn && !piece.kind.isControl, inRail: isColumn && isRail(edge, in: layout),
            holding: cells, sideWidth: layout.regions.first { $0.edge == edge }?.extent)
        layout.regions = layout.regions.map { region in
            guard region.edge == edge else { return region }
            var region = region
            switch target {
            case .column(_, let index):
                let item: LayoutItem =
                    piece.kind.isControl
                    ? .layoutRow(LayoutRow(id: UUID(), items: [.layoutPiece(placed)])) : .layoutPiece(placed)
                region.items.insert(item, at: min(max(0, index), region.items.count))
            case .row(_, let rowID, let index):
                region.items = region.items.map { item in
                    guard let row = BrowserLayoutPlan.row(item), row.id == rowID else { return item }
                    var items = row.items
                    items.insert(.layoutPiece(placed), at: min(max(0, index), items.count))
                    return .layoutRow(LayoutRow(id: row.id, items: items))
                }
            case .newRow(_, let index):
                let row = LayoutItem.layoutRow(LayoutRow(id: UUID(), items: [.layoutPiece(placed)]))
                region.items.insert(row, at: min(max(0, index), region.items.count))
                region.extent = Double(region.items.count)
            case .tray, .corner:
                break
            case .openEdge(let edge):
                let alone = edge.isSide && !piece.kind.isControl
                region.items = [
                    alone
                        ? .layoutPiece(
                            fitted(
                                piece, inSideColumn: true, holding: cells,
                                sideWidth: Double(LayoutEdge.standardSideWidth)))
                        : .layoutRow(LayoutRow(id: UUID(), items: [.layoutPiece(placed)]))
                ]
                region.extent = edge.isSide ? Double(LayoutEdge.standardSideWidth) : 1
            }
            return region
        }
        return layout
    }

    /// `layout` with `piece` in `corner`, before the piece at `index`: the
    /// corner made one of its own if it wasn't.
    private static func placing(
        _ piece: LayoutPiece, inCorner corner: LayoutCorner, at index: Int, in layout: DeviceLayout, cells: Int?
    )
        -> DeviceLayout
    {
        var layout = giving(corner, to: .own, in: layout)
        layout.corners = layout.corners.map { held in
            guard held.corner == corner else { return held }
            var held = held
            held.items.insert(
                .layoutPiece(fitted(piece, inSideColumn: false, holding: cells)),
                at: min(max(0, index), held.items.count))
            return held
        }
        return layout
    }

    /// `layout` without the piece `id`, and the piece it took: one the
    /// address field holds comes out of the field.
    static func removing(_ id: UUID, from layout: DeviceLayout) -> (layout: DeviceLayout, piece: LayoutPiece?) {
        if let (field, held) = holder(of: id, in: layout) {
            let piece = LayoutPiece(
                id: held.id, kind: held.kind, units: 1, grows: false, breadth: 0, weight: 1, holds: nil)
            return (resizing(field.holding(field.holds?.filter { $0.id != id } ?? []), in: layout), piece)
        }
        var taken: LayoutPiece?
        var layout = layout
        layout.corners = layout.corners.map { corner in
            var corner = corner
            corner.items = corner.items.filter { item in
                guard let piece = BrowserLayoutPlan.piece(item), piece.id == id else { return true }
                taken = piece
                return false
            }
            return corner
        }
        layout.regions = layout.regions.map { region in
            var region = region
            region.items = region.items.compactMap { item in
                if let piece = BrowserLayoutPlan.piece(item), piece.id == id {
                    taken = piece
                    return nil
                }
                guard let row = BrowserLayoutPlan.row(item) else { return item }
                let kept = row.items.filter { inner in
                    guard let piece = BrowserLayoutPlan.piece(inner), piece.id == id else { return true }
                    taken = piece
                    return false
                }
                return .layoutRow(LayoutRow(id: row.id, items: kept))
            }
            return region
        }
        return (layout, taken)
    }

    /// The field that names `id` among the buttons it holds, and that button.
    static func holder(of id: UUID, in layout: DeviceLayout) -> (field: LayoutPiece, held: LayoutHeldButton)? {
        for piece in readingOrder(of: layout) {
            if let held = piece.holds?.first(where: { $0.id == id }) { return (piece, held) }
        }
        return nil
    }

    /// The places a new piece is tried, in order: the end of the top bar's
    /// last row, the sidebar's first row and column, then every other edge.
    static func places(for piece: LayoutPiece, in layout: DeviceLayout) -> [BrowserLayoutEditorSession.Target] {
        var places: [BrowserLayoutEditorSession.Target] = []
        for edge in [LayoutEdge.top, .leading, .trailing, .bottom] {
            guard let region = layout.regions.first(where: { $0.edge == edge }) else { continue }
            guard region.extent > 0 else {
                places.append(.openEdge(edge))
                continue
            }
            let rows = region.items.compactMap(BrowserLayoutPlan.row)
            if let last = rows.last { places.append(.row(edge, rowID: last.id, index: last.items.count)) }
            if let first = rows.first, edge.isSide {
                places.append(.row(edge, rowID: first.id, index: first.items.count))
            }
            if edge.isSide { places.append(.column(edge, index: region.items.count)) }
            if !edge.isSide, rows.count < LayoutEdge.maximumBarRows {
                places.append(.newRow(edge, index: region.items.count))
            }
        }
        return places
    }

    // MARK: - Actions - Corners

    /// `layout` with `corner` given to `owner`. What a corner of its own
    /// held goes to whichever of its side and its bar now holds the corner,
    /// at the corner's end. The window's buttons, which stand first on the
    /// window's top edge, go with the top corner: into a corner of its own,
    /// or to the start of the bar that runs across it.
    static func giving(_ corner: LayoutCorner, to owner: LayoutCornerOwner, in layout: DeviceLayout) -> DeviceLayout {
        let held =
            layout.corners.first { $0.corner == corner }
            ?? LayoutCornerRegion(corner: corner, owner: .side, items: [])
        guard held.owner != owner else { return layout }
        var layout = layout
        var kept = held.items
        var released: [LayoutItem] = []
        if !owner.holdsPieces {
            released = kept
            kept = []
        }
        // The side's window buttons stand below a corner the side gives away.
        if corner.bar == .top, owner.takesFromSide, let buttons = sideWindowButtons(of: corner.side, in: layout) {
            layout = removing(buttons.id, from: layout).layout
            if owner.holdsPieces {
                kept.insert(.layoutPiece(buttons), at: 0)
            } else {
                layout = inserting([.layoutPiece(buttons)], intoBar: corner.bar, atStart: true, in: layout)
            }
        }
        layout.corners.removeAll { $0.corner == corner }
        layout.corners.append(LayoutCornerRegion(corner: corner, owner: owner, items: kept))
        guard !released.isEmpty else { return layout }
        let atStart = corner.side == .leading
        if owner == .bar {
            return inserting(released, intoBar: corner.bar, atStart: atStart, in: layout)
        }
        return inserting(released, intoSide: corner.side, atTop: corner.bar == .top, in: layout)
    }

    /// The window's buttons, when they stand first in the side along
    /// `edge`.
    private static func sideWindowButtons(of edge: LayoutEdge, in layout: DeviceLayout) -> LayoutPiece? {
        guard let region = layout.regions.first(where: { $0.edge == edge }), region.extent > 0,
            let first = region.items.first.flatMap(BrowserLayoutPlan.row), let lead = first.items.first,
            let piece = BrowserLayoutPlan.piece(lead), piece.kind == .windowButtons
        else { return nil }
        return piece
    }

    /// `layout` with `items` in the bar along `edge`'s row nearest the
    /// window's edge, at its start or its end, or in a new row of its own.
    private static func inserting(
        _ items: [LayoutItem], intoBar edge: LayoutEdge, atStart: Bool, in layout: DeviceLayout
    )
        -> DeviceLayout
    {
        var layout = layout
        layout.regions = layout.regions.map { region in
            guard region.edge == edge else { return region }
            var region = region
            let rows = region.items.indices.filter { BrowserLayoutPlan.row(region.items[$0]) != nil }
            guard let index = edge == .top ? rows.first : rows.last,
                let row = BrowserLayoutPlan.row(region.items[index])
            else {
                let row = LayoutItem.layoutRow(LayoutRow(id: UUID(), items: items))
                region.items.insert(row, at: edge == .top ? 0 : region.items.count)
                region.extent = Double(region.items.count)
                return region
            }
            // The window's buttons stand first in whichever row they join.
            let all = atStart ? items + row.items : row.items + items
            let joined =
                all.filter { BrowserLayoutPlan.piece($0)?.kind == .windowButtons }
                + all.filter { BrowserLayoutPlan.piece($0)?.kind != .windowButtons }
            region.items[index] = .layoutRow(LayoutRow(id: row.id, items: joined))
            return region
        }
        return layout
    }

    /// `layout` with `items` at the start of the side along `edge`'s row
    /// nearest the corner, or in a new row there.
    private static func inserting(
        _ items: [LayoutItem], intoSide edge: LayoutEdge, atTop: Bool, in layout: DeviceLayout
    )
        -> DeviceLayout
    {
        var layout = layout
        layout.regions = layout.regions.map { region in
            guard region.edge == edge else { return region }
            var region = region
            let index = atTop ? 0 : region.items.count - 1
            if region.items.indices.contains(index), let row = BrowserLayoutPlan.row(region.items[index]) {
                region.items[index] = .layoutRow(LayoutRow(id: row.id, items: items + row.items))
            } else {
                region.items.insert(.layoutRow(LayoutRow(id: UUID(), items: items)), at: atTop ? 0 : region.items.count)
            }
            return region
        }
        return layout
    }

    // MARK: - Actions - Sizing

    /// `layout` with `piece` sized as it now is, where it stood.
    static func resizing(_ piece: LayoutPiece, in layout: DeviceLayout) -> DeviceLayout {
        var layout = layout
        layout.regions = layout.regions.map { region in
            var region = region
            region.items = region.items.map { resized($0, to: piece) }
            return region
        }
        layout.corners = layout.corners.map { corner in
            var corner = corner
            corner.items = corner.items.map { resized($0, to: piece) }
            return corner
        }
        return layout
    }

    private static func resized(_ item: LayoutItem, to piece: LayoutPiece) -> LayoutItem {
        if let was = BrowserLayoutPlan.piece(item), was.id == piece.id { return .layoutPiece(piece) }
        guard let row = BrowserLayoutPlan.row(item) else { return item }
        return .layoutRow(
            LayoutRow(id: row.id, items: row.items.map { resized($0, to: piece) }))
    }

    /// `layout` with the region along `edge`, closed, opened `extent` deep:
    /// a side `extent` wide, or a bar one row tall, holding room to drop
    /// pieces in, which is also somewhere to drag the window by.
    static func opening(_ edge: LayoutEdge, extent: Double, in layout: DeviceLayout) -> DeviceLayout {
        let room = LayoutPieceKind.flexibleSpace.unsized(id: UUID())
        var layout = layout
        layout.regions = layout.regions.map { region in
            guard region.edge == edge, region.items.isEmpty else { return region }
            var region = region
            region.items = [
                edge.isSide
                    ? .layoutPiece(fitted(room, inSideColumn: true))
                    : .layoutRow(LayoutRow(id: UUID(), items: [.layoutPiece(fitted(room, inSideColumn: false))]))
            ]
            region.extent = edge.isSide ? extent : 1
            return region
        }
        return layout
    }

    /// `layout` turned round: each side on the window's other side, its
    /// corners with it.
    static func mirroring(_ layout: DeviceLayout) -> DeviceLayout {
        var layout = layout
        layout.regions = layout.regions.map { region in
            var region = region
            region.edge = mirrored(region.edge)
            return region
        }
        layout.corners = layout.corners.map { held in
            var held = held
            held.corner = mirrored(held.corner)
            return held
        }
        return layout
    }

    /// The side across the window from `edge`, or a bar itself.
    static func mirrored(_ edge: LayoutEdge) -> LayoutEdge {
        guard edge.isSide else { return edge }
        return LayoutEdge.all.first { $0.isSide && $0 != edge } ?? edge
    }

    /// The corner across the window from `corner`, at the same bar.
    static func mirrored(_ corner: LayoutCorner) -> LayoutCorner {
        LayoutCorner.all.first { $0.bar == corner.bar && $0.side != corner.side } ?? corner
    }

    /// `layout` with the side along `edge` `extent` wide: turned from a
    /// wide side to a rail or back, the pinned tabs hold the pins they held.
    static func settingExtent(of edge: LayoutEdge, to extent: Double, in layout: DeviceLayout) -> DeviceLayout {
        var layout = layout
        layout.regions = layout.regions.map { region in
            guard region.edge == edge else { return region }
            var region = region
            region.items = region.items.map { item in
                guard case .layoutPiece(let piece) = item else { return item }
                return .layoutPiece(refitted(piece, from: region.extent, to: extent))
            }
            region.extent = extent
            return region
        }
        return layout
    }

    /// `piece` down a side turned from `old` wide to `new`, holding the pins
    /// it held where it is the pinned tabs: each row of their grid across a
    /// wide side is a row's tiles down a rail, and back.
    private static func refitted(_ piece: LayoutPiece, from old: Double, to new: Double) -> LayoutPiece {
        let railWidth = Double(LayoutEdge.railMaximumWidth)
        let (wasRail, isRail) = (old <= railWidth, new <= railWidth)
        guard BrowserLayoutPlan.spreadsOverRows(piece.kind), old > 0, new > 0, wasRail != isRail,
            let span = isRail ? piece.kind.rail : piece.kind.side
        else { return piece }
        let wide = CGFloat(isRail ? old : new) - 2 * BrowserLayoutPlan.sideInset
        let perRow = BrowserLayoutEditorFrames.pinsPerRow(width: wide)
        let units = Int(piece.units)
        let held = isRail ? units * perRow : (units + perRow - 1) / perRow
        return piece.sized(units: min(max(held, span.minimum), span.maximum))
    }

    /// Whether the side along `edge` of `layout` stands as a rail.
    static func isRail(_ edge: LayoutEdge, in layout: DeviceLayout) -> Bool {
        guard edge.isSide, let region = layout.regions.first(where: { $0.edge == edge }) else { return false }
        return region.extent > 0 && region.extent <= Double(LayoutEdge.railMaximumWidth)
    }

    /// `layout` with the bar along `edge` `rows` rows tall, or closed at
    /// none: each new last row holding room to drop pieces in, and only rows
    /// of Flexible Spaces going, the last first, so the bar keeps a row for
    /// each that holds anything else.
    static func settingRows(of edge: LayoutEdge, to rows: Int, in layout: DeviceLayout) -> DeviceLayout {
        var layout = layout
        layout.regions = layout.regions.map { region in
            guard region.edge == edge, !edge.isSide else { return region }
            var kept = region.items.compactMap(BrowserLayoutPlan.row)
            let rows = min(max(rows, kept.filter(holdsPieces).count), LayoutEdge.maximumBarRows)
            guard kept.count != rows else { return region }
            while kept.count < rows {
                let room = fitted(LayoutPieceKind.flexibleSpace.unsized(id: UUID()), inSideColumn: false)
                kept.append(LayoutRow(id: UUID(), items: [.layoutPiece(room)]))
            }
            while kept.count > rows, let room = kept.lastIndex(where: { !holdsPieces($0) }) {
                kept.remove(at: room)
            }
            var region = region
            region.items = kept.map(LayoutItem.layoutRow)
            region.extent = Double(kept.count)
            return region
        }
        return layout
    }

    /// How many rows the bar holding the piece `id` in one of its rows
    /// has in `layout`, or nil where no bar's row holds it.
    static func rowsOfBar(holding id: UUID, in layout: DeviceLayout) -> Int? {
        for region in layout.regions where !region.edge.isSide {
            let rows = region.items.compactMap(BrowserLayoutPlan.row)
            if rows.contains(where: { $0.items.contains { BrowserLayoutPlan.piece($0)?.id == id } }) {
                return rows.count
            }
        }
        return nil
    }

    /// `layout` with the piece `id` in a two-row bar taking both its rows,
    /// or its own row again. Taking both, it moves to the nearer end of the
    /// bar's first row, beside the others that do there, as the bar draws
    /// them; a row it leaves empty keeps room to drop pieces in.
    static func spanningRows(of id: UUID, _ spans: Bool, in layout: DeviceLayout) -> DeviceLayout {
        var layout = layout
        layout.regions = layout.regions.map { region in
            guard !region.edge.isSide else { return region }
            let rows = region.items.compactMap(BrowserLayoutPlan.row)
            var items = rows.map(\.items)
            guard rows.count == LayoutEdge.maximumBarRows,
                let held = items.firstIndex(where: { $0.contains { BrowserLayoutPlan.piece($0)?.id == id } }),
                let index = items[held].firstIndex(where: { BrowserLayoutPlan.piece($0)?.id == id }),
                let piece = BrowserLayoutPlan.piece(items[held][index])
            else { return region }
            let sized = piece.sized(breadth: spans ? LayoutEdge.maximumBarRows : 0)
            if spans {
                let towardStart = index * 2 < items[held].count - 1
                items[held].remove(at: index)
                if items[held].isEmpty {
                    let room = fitted(LayoutPieceKind.flexibleSpace.unsized(id: UUID()), inSideColumn: false)
                    items[held] = [.layoutPiece(room)]
                }
                let spanning = { (item: LayoutItem) in
                    BrowserLayoutPlan.piece(item).map(BrowserLayoutPlan.spansRows) ?? false
                }
                // The window's buttons keep the first row's start.
                let first = items[0]
                if towardStart, !BrowserLayoutPlan.startsWithWindowButtons(region.items) {
                    items[0].insert(.layoutPiece(sized), at: first.prefix(while: spanning).count)
                } else {
                    items[0].insert(
                        .layoutPiece(sized), at: first.count - first.reversed().prefix(while: spanning).count)
                }
            } else {
                items[held][index] = .layoutPiece(sized)
            }
            var region = region
            region.items = zip(rows, items).map { .layoutRow(LayoutRow(id: $0.id, items: $1)) }
            return region
        }
        return layout
    }

    /// The fewest rows a drag leaves the bar along `edge` in `layout`: one
    /// for each row holding more than Flexible Spaces.
    static func leastRows(of edge: LayoutEdge, in layout: DeviceLayout) -> Int {
        rows(of: edge, in: layout).filter(holdsPieces).count
    }

    /// The ids of what keeps the bar along `edge` in `layout` its rows:
    /// every piece in it but its Flexible Spaces.
    static func keptPieces(of edge: LayoutEdge, in layout: DeviceLayout) -> [UUID] {
        rows(of: edge, in: layout).flatMap(\.items).compactMap(BrowserLayoutPlan.piece)
            .filter { $0.kind != .flexibleSpace }.map(\.id)
    }

    /// The pieces down the side along `edge` in `layout` that have no rail
    /// form, such as the window's buttons, which keep it wide.
    static func wideOnlyPieces(of edge: LayoutEdge, in layout: DeviceLayout) -> [UUID] {
        (layout.regions.first { $0.edge == edge }?.items ?? []).flatMap(BrowserLayoutPlan.pieces)
            .filter { !$0.kind.hasRailForm }.map(\.id)
    }

    /// The rows of the bar along `edge` in `layout`.
    private static func rows(of edge: LayoutEdge, in layout: DeviceLayout) -> [LayoutRow] {
        layout.regions.first { $0.edge == edge }?.items.compactMap(BrowserLayoutPlan.row) ?? []
    }

    /// Whether `row` holds anything but Flexible Spaces, which a drag keeps.
    private static func holdsPieces(_ row: LayoutRow) -> Bool {
        row.items.contains { BrowserLayoutPlan.piece($0)?.kind != .flexibleSpace }
    }

    /// `layout` with the region along `edge` hiding until the pointer
    /// reaches it, or shown.
    static func settingAutoHides(of edge: LayoutEdge, to autoHides: Bool, in layout: DeviceLayout) -> DeviceLayout {
        var layout = layout
        layout.regions = layout.regions.map { region in
            guard region.edge == edge else { return region }
            var region = region
            region.autoHides = autoHides
            return region
        }
        return layout
    }

    /// `layout` with the region along `edge` hiding with the sidebar, or
    /// staying when the sidebar hides.
    static func settingHidesWithSidebar(of edge: LayoutEdge, to hides: Bool, in layout: DeviceLayout) -> DeviceLayout {
        var layout = layout
        layout.regions = layout.regions.map { region in
            guard region.edge == edge else { return region }
            var region = region
            region.hidesWithSidebar = hides
            return region
        }
        return layout
    }

    /// How many cells `piece` holds where it stands in `layout`, for a piece
    /// whose size counts them, as the pinned extensions' does: a cell a unit
    /// across a bar, a row or a corner and down a rail, and rows of its
    /// columns down a wide side. Nil for a piece sized otherwise.
    private static func cells(heldBy piece: LayoutPiece, in layout: DeviceLayout) -> Int? {
        guard piece.kind == .pinnedExtensions else { return nil }
        let side = layout.regions.first { region in
            region.edge.isSide && region.items.contains { BrowserLayoutPlan.piece($0)?.id == piece.id }
        }
        guard let side, !isRail(side.edge, in: layout) else { return piece.units }
        return piece.units * cellsPerRow(breadth: piece.breadth, sideWidth: side.extent)
    }

    /// How many cells a row holds down a side `sideWidth` wide: one for each
    /// column the piece takes, or each of the side's when it takes them all.
    private static func cellsPerRow(breadth: Int, sideWidth: Double) -> Int {
        max(1, breadth > 0 ? breadth : BrowserLayoutGrid.count(ofSide: CGFloat(sideWidth)))
    }

    /// `width` settled to a side's: a rail one unit wide, or a wide side on
    /// a whole number of columns, whichever it is nearer.
    static func settledWidth(_ width: Double) -> Double {
        Double(BrowserLayoutGrid.settled(CGFloat(width)))
    }

    /// `piece` sized as it starts down a side's column, down a rail when
    /// `inRail`, or in a bar or a row. A piece whose size counts the cells
    /// it holds, given as `cells`, holds as many where it lands as it can,
    /// down a side `sideWidth` wide in rows of its columns.
    static func fitted(
        _ piece: LayoutPiece, inSideColumn: Bool, inRail: Bool = false, holding cells: Int? = nil,
        sideWidth: Double? = nil
    ) -> LayoutPiece {
        // Only down a side's column does a piece take part of the width.
        let breadth =
            inSideColumn && piece.kind.sideColumns > 0 && piece.breadth >= piece.kind.sideColumns ? piece.breadth : 0
        let along = inRail ? piece.kind.rail : piece.kind.side
        let span = (inSideColumn ? along : piece.kind.bar) ?? piece.kind.bar ?? piece.kind.side
        guard let span else { return piece.sized(units: 1, grows: false, breadth: 0) }
        if let cells, !span.grows {
            let perRow =
                inSideColumn && !inRail
                ? cellsPerRow(breadth: breadth, sideWidth: sideWidth ?? Double(LayoutEdge.standardSideWidth)) : 1
            let units = (cells + perRow - 1) / perRow
            return piece.sized(units: min(max(units, span.minimum), span.maximum), grows: false, breadth: breadth)
        }
        // A size the piece may keep where it lands stays, so moving a piece
        // never undoes the size the person gave it.
        if piece.grows, span.grows { return piece.sized(breadth: breadth) }
        if !piece.grows, (span.minimum...span.maximum).contains(Int(piece.units)) {
            return piece.sized(breadth: breadth)
        }
        return piece.sized(units: span.standard, grows: span.grows, breadth: breadth)
    }
}

extension BrowserLayoutEditorSession.Target {
    /// The edge the target lies along, or nil for the tray.
    var edge: LayoutEdge? {
        switch self {
        case .column(let edge, _), .row(let edge, _, _), .newRow(let edge, _), .openEdge(let edge): edge
        case .tray, .corner: nil
        }
    }
}

extension LayoutPieceKind {
    /// Whether the piece is a button, which stands in a row.
    var isControl: Bool { controlUnits != nil }

    /// A new piece of this kind with no size yet, a size no place allows, so
    /// wherever it lands it starts at that place's standard size.
    func unsized(id: UUID) -> LayoutPiece {
        LayoutPiece(id: id, kind: self, units: 0, grows: false, breadth: 0, weight: 1, holds: nil)
    }
}

extension LayoutPiece {
    /// The piece with what it is given changed and the rest of its size
    /// kept: its units along its region, whether it grows, the columns it
    /// takes across a side, and its share beside other growers.
    func sized(units: Int? = nil, grows: Bool? = nil, breadth: Int? = nil, weight: Int? = nil) -> LayoutPiece {
        LayoutPiece(
            id: id, kind: kind, units: units ?? self.units, grows: grows ?? self.grows,
            breadth: breadth ?? self.breadth,
            weight: weight ?? self.weight, holds: holds)
    }

    /// The piece holding `holds`, its size kept.
    func holding(_ holds: [LayoutHeldButton]) -> LayoutPiece {
        LayoutPiece(id: id, kind: kind, units: units, grows: grows, breadth: breadth, weight: weight, holds: holds)
    }
}
