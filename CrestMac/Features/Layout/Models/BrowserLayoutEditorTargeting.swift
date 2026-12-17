import SwiftUI

/// Where a dragged piece lands for a point: the tray, which takes it out, a
/// closed edge's grip, which opens the edge, or the row or the place down a
/// column nearest it.
///
/// The editor draws the layout with the piece already where it would land,
/// so the frames it reads are of that layout. The places it names are of the
/// layout the core holds, `base`, which every move is made over: a row or a
/// side the drawn layout opened only for the piece stays the target it was.
@MainActor
struct BrowserLayoutEditorTargeting {
    // MARK: - Variables

    /// The layout as the editor draws it.
    let plan: BrowserLayoutPlan
    /// The layout the core holds.
    let base: DeviceLayout
    let frame: BrowserLayoutEditorFrame
    let frames: BrowserLayoutEditorFrames
    let dragged: LayoutPiece?
    /// Where the piece would land now.
    let current: BrowserLayoutEditorSession.Target?

    // MARK: - Actions - Targeting

    func target(at point: CGPoint) -> BrowserLayoutEditorSession.Target? {
        // Over the slot the piece left open where it would land, it stays.
        if let dragged, let current, let slot = frames.pieces[dragged.id], slot.insetBy(dx: -2, dy: -2).contains(point)
        {
            return current
        }
        for zone in frame.closedEdges(of: base) where zone.rect.insetBy(dx: -12, dy: -12).contains(point) {
            return .openEdge(zone.edge)
        }
        if frame.tray.contains(point) { return .tray }
        if let corner = cornerTarget(at: point) { return corner }
        for region in plan.layout.regions where region.extent > 0 && frame.rect(of: region.edge).contains(point) {
            // A side or bar drawn open only for the piece is the edge it opens.
            guard let held = base.regions.first(where: { $0.edge == region.edge }), held.extent > 0 else {
                return .openEdge(region.edge)
            }
            return region.edge.isSide ? sideTarget(region, at: point) : barTarget(region, at: point)
        }
        return nil
    }

    /// A corner's handle, which a piece dropped on makes a corner of its
    /// own, or the place in a corner of its own nearest `point`.
    private func cornerTarget(at point: CGPoint) -> BrowserLayoutEditorSession.Target? {
        for corner in frame.handledCorners {
            let handle = frame.handle(of: corner)
            if hypot(point.x - handle.x, point.y - handle.y) <= Self.handleReach, !holdsOwn(corner) {
                return .corner(corner, index: Int.max)
            }
        }
        for corner in frame.handledCorners where frame.owners[corner] == .own {
            guard frame.rect(of: corner).contains(point) else { continue }
            // A corner drawn of its own only for the piece is where it lands.
            guard holdsOwn(corner) else { return current }
            return .corner(corner, index: index(in: BrowserLayoutPlan.row(of: plan.corner(corner)), at: point.x))
        }
        return nil
    }

    /// How near a corner's handle a dropped piece lands in the corner.
    private static let handleReach: CGFloat = 20

    /// Whether the core holds `corner` as one of its own.
    private func holdsOwn(_ corner: LayoutCorner) -> Bool {
        base.corners.contains { $0.corner == corner && $0.owner.holdsPieces }
    }

    private func barTarget(_ region: LayoutRegion, at point: CGPoint) -> BrowserLayoutEditorSession.Target? {
        let rows = region.items.compactMap(BrowserLayoutPlan.row)
        for row in rows {
            guard let rect = frames.rows[row.id], point.y >= rect.minY, point.y <= rect.maxY else { continue }
            // A row drawn only for the piece is the new row it stands in.
            guard holds(row) else { return current }
            return .row(region.edge, rowID: row.id, index: index(in: row, at: point.x))
        }
        guard rows.filter(holds).count < LayoutEdge.maximumBarRows else { return nil }
        let rect = frame.rect(of: region.edge)
        let held = base.regions.first { $0.edge == region.edge }?.items.count ?? 0
        return .newRow(region.edge, index: point.y < rect.midY ? 0 : held)
    }

    private func sideTarget(_ region: LayoutRegion, at point: CGPoint) -> BrowserLayoutEditorSession.Target? {
        let isControl = dragged?.kind.isControl ?? false
        for item in region.items {
            guard let row = BrowserLayoutPlan.row(item), let rect = frames.rows[row.id], rect.contains(point),
                isControl, holds(row)
            else { continue }
            return .row(region.edge, rowID: row.id, index: index(in: row, at: point.x))
        }
        // Counted among the items the core holds once the dragged one is
        // lifted out, as the move inserts it.
        let held = Set(heldItems(of: region.edge).map(BrowserLayoutPlan.identity))
        var index = 0
        for item in region.items.filter({ !isDragged($0) && held.contains(BrowserLayoutPlan.identity($0)) }) {
            guard let rect = frames.item(item), point.y > rect.midY else { continue }
            index += 1
        }
        return .column(region.edge, index: index)
    }

    /// The place in `row` before the first piece whose middle lies past `x`,
    /// counted among the pieces left once the dragged one is lifted out.
    private func index(in row: LayoutRow, at x: CGFloat) -> Int {
        var index = 0
        for item in row.items.filter({ !isDragged($0) }) {
            guard let piece = BrowserLayoutPlan.piece(item), let rect = frames.pieces[piece.id], x > rect.midX
            else { continue }
            index += 1
        }
        return index
    }

    private func isDragged(_ item: LayoutItem) -> Bool {
        guard let dragged else { return false }
        return BrowserLayoutPlan.piece(item)?.id == dragged.id
    }

    /// Whether the core holds `row`, rather than the drawn layout making it
    /// only for the piece.
    private func holds(_ row: LayoutRow) -> Bool {
        base.regions.contains { $0.items.contains { BrowserLayoutPlan.row($0)?.id == row.id } }
    }

    private func heldItems(of edge: LayoutEdge) -> [LayoutItem] {
        base.regions.first { $0.edge == edge }?.items ?? []
    }
}
