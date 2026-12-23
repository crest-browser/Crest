import SwiftUI

/// Where a dragged piece lands for a point: the tray, which takes it out, a
/// closed edge's grip, which opens the edge, a button or a group it shares its
/// place with, a corner, a place among the address field's buttons, or the row or the place down a column nearest
/// it.
///
/// A drag aims by the layout as the editor drew it when the drag began, not
/// as it draws it with the piece where it would land: the room the pieces
/// make for the piece never moves what lies under the pointer, so the piece
/// doesn't hunt back and forth between two places.
@MainActor
struct BrowserLayoutEditorTargeting {
    // MARK: - Types

    /// What stands side by side across a side.
    private struct Line {
        /// How near its top or bottom, over what stands on it, a piece goes
        /// above or below it rather than beside.
        private static let edgeReach: CGFloat = 12

        /// The room from the first of them to the last, as tall as the
        /// tallest.
        private(set) var band: CGRect
        private(set) var items: [(id: UUID, rect: CGRect)] = []

        init(band: CGRect) {
            self.band = band
        }

        /// Puts the item `id` at `rect` on the line, or only the room it
        /// took where it is lifted out.
        mutating func add(_ id: UUID?, at rect: CGRect) {
            band = band.union(rect)
            if let id { items.append((id, rect)) }
        }

        /// Whether a piece at `point` goes on the line: anywhere level with
        /// it, but not near its top or bottom over what stands there.
        func takes(_ point: CGPoint) -> Bool {
            guard point.y >= band.minY, point.y <= band.maxY else { return false }
            let isOver = items.contains { $0.rect.minX <= point.x && point.x <= $0.rect.maxX }
            let reach = isOver ? min(Self.edgeReach, band.height / 4) : 0
            return point.y >= band.minY + reach && point.y <= band.maxY - reach
        }
    }

    /// One drag's aim over one layout.
    @MainActor
    private struct Aim {
        let targeting: BrowserLayoutEditorTargeting
        let base: DeviceLayout
        let dragged: LayoutPiece?
        /// Where in the dragged piece the pointer holds it.
        let grab: UnitPoint

        private var plan: BrowserLayoutPlan { targeting.plan }
        private var frame: BrowserLayoutEditorFrame { targeting.frame }
        private var frames: BrowserLayoutEditorFrames { targeting.frames }

        func target(at point: CGPoint) -> BrowserLayoutEditorSession.Target? {
            for zone in frame.closedEdges(of: base) where zone.rect.insetBy(dx: -8, dy: -8).contains(point) {
                return .openEdge(zone.edge)
            }
            if let handle = handleTarget(at: point) { return handle }
            // Over the middle of the group it came out of, it goes back.
            if joinable(at: point).map(holdsDragged) == true { return nil }
            if let group = groupTarget(at: point) { return group }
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
        /// own.
        private func handleTarget(at point: CGPoint) -> BrowserLayoutEditorSession.Target? {
            for corner in frame.handledCorners {
                let handle = frame.handle(of: corner)
                if hypot(point.x - handle.x, point.y - handle.y) <= Self.handleReach, !holdsOwn(corner) {
                    return .cornerHandle(corner)
                }
            }
            return nil
        }

        /// In a group with the button or buttons under `point`, for a button
        /// or a group over the middle half of them along the run they stand
        /// in. Over the quarter at either end it stays beside them, and the
        /// core stands one too many for a group beside it too.
        private func groupTarget(at point: CGPoint) -> BrowserLayoutEditorSession.Target? {
            joinable(at: point).flatMap { piece in
                piece.actions.map { .group(piece.id, index: $0.cells.count, split: $0.split) }
            }
        }

        /// The button or group whose middle half lies under `point`, where a
        /// button or a group is dragged that isn't it.
        private func joinable(at point: CGPoint) -> LayoutPiece? {
            guard let dragged, dragged.actions != nil, let placement = frames.placement(at: point),
                placement.piece.actions != nil, placement.piece.id != dragged.id
            else { return nil }
            let frame = placement.frame
            let middle =
                placement.form.isAcross
                ? frame.insetBy(dx: frame.width / 4, dy: 0) : frame.insetBy(dx: 0, dy: frame.height / 4)
            return middle.contains(point) ? placement.piece : nil
        }

        /// Whether `group` is the one the dragged button came out of.
        private func holdsDragged(_ group: LayoutPiece) -> Bool {
            dragged?.actions?.cells.first.map { group.includes($0.id) } == true
        }

        /// The place in a corner of its own nearest `point`.
        private func cornerTarget(at point: CGPoint) -> BrowserLayoutEditorSession.Target? {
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
            guard let dragged, dragged.part.command != nil, !dragged.isGroup else { return nil }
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

        /// The row under `point`, for a piece that goes in one; or the line
        /// under it, beside what stands there; or a line of the piece's own
        /// between two others. The core finds what room a line has.
        private func sideTarget(_ region: LayoutRegion, at point: CGPoint) -> BrowserLayoutEditorSession.Target? {
            for item in region.items {
                guard let row = BrowserLayoutPlan.row(item), let rect = frames.rows[row.id], takesRow(rect, at: point)
                else { continue }
                return .row(region.edge, rowID: row.id, index: index(in: row, at: point.x))
            }
            let side = frame.rect(of: region.edge)
            let grid = BrowserLayoutGrid(width: side.width)
            let held = dragged.flatMap { frames.pieces[$0.id] }.map { $0.width * grab.x } ?? 0
            let start = side.minX + BrowserLayoutGrid.inset
            let column = Int(((point.x - held - start) / grid.pitch).rounded())
            let lines = lines(of: region)
            // Counted among the items once the dragged one is lifted out, as
            // the move inserts it.
            let index = lines.filter { point.y > $0.band.midY }.reduce(0) { $0 + $1.items.count }
            guard let line = lines.first(where: { $0.takes(point) }), let item = line.items.first else {
                return .column(region.edge, index: index, column: column)
            }
            return .line(
                region.edge, beside: item.id, index: index, column: column,
                over: min(max(Int(((point.x - start) / grid.pitch).rounded(.down)), 0), grid.count - 1))
        }

        /// Whether the dragged piece goes in the row drawn at `rect` from
        /// `point`: a button anywhere over it, and any other piece a row
        /// takes over its middle, so it still goes above or below the row.
        private func takesRow(_ rect: CGRect, at point: CGPoint) -> Bool {
            guard let dragged, dragged.kind.sharesRows else { return false }
            return rect.insetBy(dx: 0, dy: dragged.kind.isControl ? 0 : rect.height / 4).contains(point)
        }

        /// The lines down the side `region` draws, from its top, each with
        /// what stands on it once the dragged piece is lifted out.
        private func lines(of region: LayoutRegion) -> [Line] {
            var lines: [Line] = []
            for item in region.items {
                guard let rect = frames.item(item) else { continue }
                if lines.last?.band.minY != rect.minY { lines.append(Line(band: rect)) }
                lines[lines.count - 1].add(isDragged(item) ? nil : BrowserLayoutPlan.identity(item), at: rect)
            }
            return lines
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

    /// Where `dragged` lands at `point`, held there by `grab`, in `base`, the
    /// layout the core holds, which every move is made over.
    func target(
        at point: CGPoint, base: DeviceLayout, dragged: LayoutPiece?, grab: UnitPoint
    ) -> BrowserLayoutEditorSession.Target? {
        let aim = Aim(targeting: self, base: base, dragged: dragged, grab: grab)
        return aim.target(at: point)
    }
}
