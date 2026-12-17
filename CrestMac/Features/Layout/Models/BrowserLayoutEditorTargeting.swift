import SwiftUI

/// Where a dragged piece lands for a point: the region under it, the row or
/// the place down a column nearest it, or a closed edge it is dropped on.
@MainActor
struct BrowserLayoutEditorTargeting {
    // MARK: - Variables

    let plan: BrowserLayoutPlan
    let frame: BrowserLayoutEditorFrame
    let frames: BrowserLayoutEditorFrames
    let dragged: LayoutPiece?

    // MARK: - Actions - Targeting

    func target(at point: CGPoint) -> BrowserLayoutEditorSession.Target? {
        for zone in frame.closedEdges(of: plan) where zone.rect.insetBy(dx: -12, dy: -12).contains(point) {
            return .openEdge(zone.edge)
        }
        for region in plan.layout.regions where region.extent > 0 && frame.rect(of: region.edge).contains(point) {
            return region.edge.isSide ? sideTarget(region, at: point) : barTarget(region, at: point)
        }
        return nil
    }

    private func barTarget(_ region: LayoutRegion, at point: CGPoint) -> BrowserLayoutEditorSession.Target? {
        let rows = region.items.compactMap(BrowserLayoutPlan.row)
        for row in rows {
            guard let rect = frames.rows[row.id], point.y >= rect.minY, point.y <= rect.maxY else { continue }
            return .row(region.edge, rowID: row.id, index: index(in: row, at: point.x))
        }
        guard rows.count < LayoutEdge.maximumBarRows else { return nil }
        let rect = frame.rect(of: region.edge)
        return .newRow(region.edge, index: point.y < rect.midY ? 0 : region.items.count)
    }

    private func sideTarget(_ region: LayoutRegion, at point: CGPoint) -> BrowserLayoutEditorSession.Target {
        let isControl = dragged?.kind.isControl ?? false
        for item in region.items {
            guard let row = BrowserLayoutPlan.row(item), let rect = frames.rows[row.id], rect.contains(point),
                isControl
            else { continue }
            return .row(region.edge, rowID: row.id, index: index(in: row, at: point.x))
        }
        // Counted among the items left once the dragged one is lifted out,
        // as the move inserts it.
        var index = 0
        for (position, item) in region.items.filter({ !isDragged($0) }).enumerated() {
            guard let rect = frames.item(item), point.y > rect.midY else { continue }
            index = position + 1
        }
        return .column(region.edge, index: index)
    }

    /// The place in `row` before the first piece whose middle lies past `x`,
    /// counted among the pieces left once the dragged one is lifted out.
    private func index(in row: LayoutRow, at x: CGFloat) -> Int {
        var index = 0
        for (position, item) in row.items.filter({ !isDragged($0) }).enumerated() {
            guard let piece = BrowserLayoutPlan.piece(item), let rect = frames.pieces[piece.id], x > rect.midX
            else { continue }
            index = position + 1
        }
        return index
    }

    private func isDragged(_ item: LayoutItem) -> Bool {
        guard let dragged else { return false }
        return BrowserLayoutPlan.piece(item)?.id == dragged.id
    }

    /// Where the line showing `target` is drawn.
    func indicator(for target: BrowserLayoutEditorSession.Target) -> CGRect? {
        switch target {
        case .openEdge:
            return nil
        case .newRow(let edge, let index):
            let rect = frame.rect(of: edge)
            return CGRect(
                x: rect.minX + 8, y: index == 0 ? rect.minY : rect.maxY - 3, width: rect.width - 16, height: 3)
        case .row(_, let rowID, let index):
            guard let row = rowFrame(rowID) else { return nil }
            let pieces = row.items.compactMap(BrowserLayoutPlan.piece).filter { $0.id != dragged?.id }
            let rect = frames.rows[rowID] ?? .zero
            let x: CGFloat
            if index < pieces.count, let next = frames.pieces[pieces[index].id] {
                x = next.minX - 4
            } else if let last = pieces.last.flatMap({ frames.pieces[$0.id] }) {
                x = last.maxX + 2
            } else {
                x = rect.minX + 4
            }
            return CGRect(x: x, y: rect.minY + 4, width: 3, height: max(0, rect.height - 8))
        case .column(let edge, let index):
            guard let region = plan.layout.regions.first(where: { $0.edge == edge }) else { return nil }
            // The same items the target counted: those left once the dragged
            // one is lifted out.
            let items = region.items.filter { !isDragged($0) }
            let rect = frame.rect(of: edge)
            let y: CGFloat
            if index < items.count, let next = frames.item(items[index]) {
                y = next.minY - 2
            } else if let last = items.last.flatMap(frames.item) {
                y = last.maxY + 1
            } else {
                y = rect.minY + 60
            }
            return CGRect(x: rect.minX + 10, y: y, width: rect.width - 20, height: 3)
        }
    }

    private func rowFrame(_ id: UUID) -> LayoutRow? {
        plan.layout.regions.lazy.flatMap(\.items).compactMap(BrowserLayoutPlan.row).first { $0.id == id }
    }
}
