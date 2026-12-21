import SwiftUI

/// Where a dragged piece lands for a point: the tray, which takes it out, a
/// closed edge's grip, which opens the edge, a corner, a place among the
/// address field's buttons, or the row or the place down a column nearest
/// it.
///
/// A drag aims by the layout as the editor drew it when the drag began, not
/// as it draws it with the piece where it would land: the room the pieces
/// make for the piece never moves what lies under the pointer, so the piece
/// doesn't hunt back and forth between two places.
@MainActor
struct BrowserLayoutEditorTargeting {
    // MARK: - Types

    /// One drag's aim over one layout.
    @MainActor
    private struct Aim {
        let targeting: BrowserLayoutEditorTargeting
        let base: DeviceLayout
        let dragged: LayoutPiece?

        private var plan: BrowserLayoutPlan { targeting.plan }
        private var frame: BrowserLayoutEditorFrame { targeting.frame }
        private var frames: BrowserLayoutEditorFrames { targeting.frames }

        func target(at point: CGPoint) -> BrowserLayoutEditorSession.Target? {
            for zone in frame.closedEdges(of: base) where zone.rect.insetBy(dx: -8, dy: -8).contains(point) {
                return .openEdge(zone.edge)
            }
            if let corner = cornerTarget(at: point) { return corner }
            if let field = fieldTarget(at: point) { return field }
            for region in plan.layout.regions where region.extent > 0 {
                let rect = frame.rect(of: region.edge)
                guard rect.width > 0, rect.height > 0 else { continue }
                if rect.contains(point) {
                    return region.edge.isSide ? sideTarget(region, at: point) : barTarget(region, at: point)
                }
                // Just past a bar's inner edge, a new row on that side.
                if !region.edge.isSide, newRowBand(of: region.edge, in: rect).contains(point) {
                    let rows = region.items.compactMap(BrowserLayoutPlan.row).count
                    guard rows < LayoutEdge.maximumBarRows else { return barTarget(region, at: point) }
                    return .newRow(region.edge, index: region.edge == .top ? region.items.count : 0)
                }
            }
            if frame.tray.contains(point) { return .tray }
            return nil
        }

        private func newRowBand(of edge: LayoutEdge, in rect: CGRect) -> CGRect {
            // The band beside it, short of the editor's controls.
            let reach = frame.band
            return CGRect(
                x: rect.minX, y: edge == .top ? rect.maxY : rect.minY - reach, width: rect.width, height: reach)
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
                return .corner(corner, index: index(in: BrowserLayoutPlan.row(of: plan.corner(corner)), at: point.x))
            }
            return nil
        }

        /// How near a corner's handle a dropped piece lands in the corner.
        private static let handleReach: CGFloat = 20

        /// How far in from an address field's ends a button dropped there
        /// still lands beside the field rather than in it.
        private static let fieldEndReach: CGFloat = 14

        /// A place among the buttons of the address field under `point`, for
        /// a button that fits there: at the field's start or its end,
        /// whichever half `point` is over, before the first button there
        /// whose middle lies past it. Near the field's own ends the point
        /// stays its row's, so a button still lands beside the field.
        private func fieldTarget(at point: CGPoint) -> BrowserLayoutEditorSession.Target? {
            guard let dragged, dragged.kind.fitsInField else { return nil }
            let fields = frames.placements.filter { placement in
                placement.piece.kind.holdsButtons && !placement.form.isRail && placement.piece.id != dragged.id
            }
            guard let field = fields.first(where: { $0.frame.insetBy(dx: Self.fieldEndReach, dy: 0).contains(point) })
            else { return nil }
            let leads = point.x < field.frame.midX
            let index = frames.heldButtons(of: field, in: plan).filter { button in
                button.held.leads == leads && button.held.id != dragged.id && point.x > button.frame.midX
            }.count
            return .field(field.piece.id, leads: leads, index: index)
        }

        /// Whether the core holds `corner` as one of its own.
        private func holdsOwn(_ corner: LayoutCorner) -> Bool {
            base.corners.contains { $0.corner == corner && $0.owner.holdsPieces }
        }

        /// The row of the bar nearest `point`, at the place along it nearest.
        private func barTarget(_ region: LayoutRegion, at point: CGPoint) -> BrowserLayoutEditorSession.Target? {
            let rows = region.items.compactMap(BrowserLayoutPlan.row).compactMap { row in
                frames.rows[row.id].map { (row, $0) }
            }
            let nearest = rows.min { distance(from: point.y, to: $0.1) < distance(from: point.y, to: $1.1) }
            guard let row = nearest?.0 else { return nil }
            return .row(region.edge, rowID: row.id, index: index(in: row, at: point.x))
        }

        private func distance(from y: CGFloat, to rect: CGRect) -> CGFloat {
            y < rect.minY ? rect.minY - y : y > rect.maxY ? y - rect.maxY : 0
        }

        private func sideTarget(_ region: LayoutRegion, at point: CGPoint) -> BrowserLayoutEditorSession.Target? {
            let isControl = dragged?.kind.isControl ?? false
            for item in region.items {
                guard let row = BrowserLayoutPlan.row(item), let rect = frames.rows[row.id], rect.contains(point),
                    isControl
                else { continue }
                return .row(region.edge, rowID: row.id, index: index(in: row, at: point.x))
            }
            // Counted among the items once the dragged one is lifted out, as
            // the move inserts it.
            var index = 0
            for item in region.items.filter({ !isDragged($0) }) {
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
    }

    // MARK: - Variables

    let plan: BrowserLayoutPlan
    let frame: BrowserLayoutEditorFrame
    let frames: BrowserLayoutEditorFrames

    // MARK: - Actions - Targeting

    /// Where `dragged` lands at `point`, in `base`, the layout the core
    /// holds, which every move is made over.
    func target(at point: CGPoint, base: DeviceLayout, dragged: LayoutPiece?) -> BrowserLayoutEditorSession.Target? {
        let aim = Aim(targeting: self, base: base, dragged: dragged)
        return aim.target(at: point)
    }
}
