import SwiftUI

/// The editor's changes to a layout, each a whole new candidate the core
/// checks: a piece moved, taken out, resized, or an edge widened or hidden.
/// Nothing here decides what is legal; the core does.
@MainActor
enum BrowserLayoutEdit {
    // MARK: - Actions - Moving

    /// `layout` with `piece` taken from wherever it stands and put at
    /// `target`, sized as it starts there.
    static func moving(_ piece: LayoutPiece, to target: BrowserLayoutEditorSession.Target, in layout: DeviceLayout)
        -> DeviceLayout
    {
        var layout = removing(piece.id, from: layout).layout
        guard let edge = target.edge else { return layout }
        let isColumn: Bool
        if case .column = target { isColumn = true } else { isColumn = false }
        let placed = fitted(piece, inSideColumn: isColumn && !piece.kind.isControl)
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
            case .tray:
                break
            case .openEdge(let edge):
                let alone = edge.isSide && !piece.kind.isControl
                region.items = [
                    alone
                        ? .layoutPiece(fitted(piece, inSideColumn: true))
                        : .layoutRow(LayoutRow(id: UUID(), items: [.layoutPiece(placed)]))
                ]
                region.extent = edge.isSide ? Double(LayoutEdge.standardSideWidth) : 1
            }
            return region
        }
        return layout
    }

    /// `layout` without the piece `id`, and the piece it took.
    static func removing(_ id: UUID, from layout: DeviceLayout) -> (layout: DeviceLayout, piece: LayoutPiece?) {
        var taken: LayoutPiece?
        var layout = layout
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

    // MARK: - Actions - Sizing

    /// `layout` with the piece `id` taking `units`, or growing.
    static func resizing(_ id: UUID, units: Int, grows: Bool, in layout: DeviceLayout) -> DeviceLayout {
        var layout = layout
        layout.regions = layout.regions.map { region in
            var region = region
            region.items = region.items.map { resized($0, id: id, units: units, grows: grows) }
            return region
        }
        return layout
    }

    private static func resized(_ item: LayoutItem, id: UUID, units: Int, grows: Bool) -> LayoutItem {
        if let piece = BrowserLayoutPlan.piece(item), piece.id == id {
            return .layoutPiece(LayoutPiece(id: piece.id, kind: piece.kind, units: units, grows: grows))
        }
        guard let row = BrowserLayoutPlan.row(item) else { return item }
        return .layoutRow(
            LayoutRow(id: row.id, items: row.items.map { resized($0, id: id, units: units, grows: grows) }))
    }

    /// `layout` with the side along `edge` `extent` wide.
    static func settingExtent(of edge: LayoutEdge, to extent: Double, in layout: DeviceLayout) -> DeviceLayout {
        var layout = layout
        layout.regions = layout.regions.map { region in
            guard region.edge == edge else { return region }
            var region = region
            region.extent = extent
            return region
        }
        return layout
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

    /// `width` rounded to a side's: a rail between its narrowest and widest,
    /// or a wide side between its, whichever it is nearer.
    static func settledWidth(_ width: Double) -> Double {
        let railMaximum = Double(LayoutEdge.railMaximumWidth)
        let wideMinimum = Double(LayoutEdge.wideMinimumWidth)
        if width < (railMaximum + wideMinimum) / 2 {
            return min(railMaximum, max(Double(LayoutEdge.railMinimumWidth), width.rounded()))
        }
        return min(Double(LayoutEdge.wideMaximumWidth), max(wideMinimum, width.rounded()))
    }

    /// `piece` sized as it starts down a side's column, or in a bar or a row.
    static func fitted(_ piece: LayoutPiece, inSideColumn: Bool) -> LayoutPiece {
        let span = (inSideColumn ? piece.kind.side : piece.kind.bar) ?? piece.kind.bar ?? piece.kind.side
        guard let span else { return LayoutPiece(id: piece.id, kind: piece.kind, units: 1, grows: false) }
        // A size the piece may keep where it lands stays, so moving a piece
        // never undoes the size the person gave it.
        if piece.grows, span.grows { return piece }
        if !piece.grows, (span.minimum...span.maximum).contains(Int(piece.units)) { return piece }
        return LayoutPiece(id: piece.id, kind: piece.kind, units: span.standard, grows: span.grows)
    }
}

extension BrowserLayoutEditorSession.Target {
    /// The edge the target lies along, or nil for the tray.
    var edge: LayoutEdge? {
        switch self {
        case .column(let edge, _), .row(let edge, _, _), .newRow(let edge, _), .openEdge(let edge): edge
        case .tray: nil
        }
    }
}

extension LayoutPieceKind {
    /// Whether the piece is a button, which stands in a row.
    var isControl: Bool { controlWidth != nil }

    /// A new piece of this kind with no size yet, a size no place allows, so
    /// wherever it lands it starts at that place's standard size.
    func unsized(id: UUID) -> LayoutPiece {
        LayoutPiece(id: id, kind: self, units: 0, grows: false)
    }
}
