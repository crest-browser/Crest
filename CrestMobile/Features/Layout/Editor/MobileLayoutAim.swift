import CoreGraphics
import Foundation

/// Where a carried piece would land for each place its finger goes. It knows
/// the window as it stood when the piece was lifted, so what moves out of the
/// way never changes the aim. The core says whether a layout may hold the
/// piece there, so an aim names every place it might mean, best first.
@MainActor
struct MobileLayoutAim {
    // MARK: - Static Variables

    /// The most of a row, at its top and at its bottom, that means a line of
    /// the piece's own beside it.
    private static let rowEdge: CGFloat = 8
    private static let rowEdgeShare: CGFloat = 0.18

    // MARK: - Variables

    let piece: LayoutPiece
    /// Whether the piece comes from the tray, so it stands nowhere yet.
    let isNew: Bool
    let ground: MobileLayoutGround
    let map: MobileLayoutMap
    let standing: MobileLayoutStanding

    // MARK: - Actions - Aiming

    /// Where the piece might land at `point` over `edge`, the likeliest first.
    /// Over the tray it leaves the layout, and anywhere else it has no place.
    func targets(at point: CGPoint, over edge: LayoutEdge?) -> [LayoutTarget] {
        guard let edge else {
            return !isNew && ground.tray.contains(point) ? [.layoutTrayTarget(LayoutTrayTarget())] : []
        }
        guard map.isOpen(edge) else { return [.layoutOpenEdgeTarget(LayoutOpenEdgeTarget(edge: edge))] }
        return edge.isSide ? places(at: point, down: edge) : places(at: point, across: edge)
    }

    /// Down a side: in the row under the finger, and on a line of its own.
    private func places(at point: CGPoint, down edge: LayoutEdge) -> [LayoutTarget] {
        let lines = map.lines(along: edge)
        let isColumn = edge == ground.placement.column?.edge
        let runsAcross = isColumn && ground.columnRunsAcross
        let position = runsAcross ? point.x : point.y
        let own = lines.first { !$0.holdsOthers(than: piece.id) }
        let lifted = own.flatMap(frame).map { MobileAimSpan($0, isAcross: runsAcross) }
        let boundaries = lines.filter { $0.isRow || $0.id != piece.id }.map { line in
            frame(of: line).map { MobileAimSpan($0, isAcross: runsAcross).boundary(for: lifted) }
        }
        let room = ground.room(of: edge)
        let (start, length) = runsAcross ? (room.minX, room.width) : (room.minY, room.height)
        // The system's column may not say where its buttons are, which then
        // share it evenly.
        let share = Int((position - start) / max(length, 1) * CGFloat(boundaries.count + 1))
        let even = min(max(share, 0), boundaries.count)
        let index = boundaries.contains { $0 != nil } ? index(at: position, among: boundaries) : even
        // A piece that has a row to itself is still in it just before or just
        // after it, where a line of its own would look the same.
        if let own, own.isRow, let line = lines.firstIndex(where: { $0.id == own.id }),
            [line, line + 1].contains(index)
        {
            return [place(in: own, along: edge, at: position, isUpright: !runsAcross)]
        }
        let alone = LayoutTarget.layoutColumnTarget(LayoutColumnTarget(edge: edge, index: index, column: nil))
        guard piece.kind.sharesRows, !isColumn, let row = lines.first(where: { isWithin($0, point.y) }) else {
            return [alone]
        }
        let isRail = map.isRail(edge)
        return [place(in: row, along: edge, at: isRail ? point.y : point.x, isUpright: isRail), alone]
    }

    /// Across a bar: in the row under the finger, or past the bar in a new one.
    private func places(at point: CGPoint, across edge: LayoutEdge) -> [LayoutTarget] {
        let rows = map.lines(along: edge)
        guard !rows.isEmpty else { return [.layoutOpenEdgeTarget(LayoutOpenEdgeTarget(edge: edge))] }
        let room = ground.room(of: edge)
        let isTop = edge.inward.y > 0
        let past = isTop ? point.y - room.maxY : room.minY - point.y
        if past > 0, rows.count < LayoutEdge.maximumBarRows, rows.contains(where: { $0.holdsOthers(than: piece.id) }) {
            return [.layoutNewRowTarget(LayoutNewRowTarget(edge: edge, index: isTop ? rows.count : 0))]
        }
        let start = isTop ? room.maxY - CGFloat(rows.count) * MobileLayoutBar.rowHeight : room.minY
        let number = Int(((point.y - start) / MobileLayoutBar.rowHeight).rounded(.down))
        return [place(in: rows[min(max(number, 0), rows.count - 1)], along: edge, at: point.x, isUpright: false)]
    }

    private func place(in row: MobileLayoutMap.Line, along edge: LayoutEdge, at position: CGFloat, isUpright: Bool)
        -> LayoutTarget
    {
        let own = row.entries.first { $0.id == piece.id }
        let lifted = own.flatMap { standing.frames[$0.id] }.map { MobileAimSpan($0, isAcross: !isUpright) }
        let boundaries = row.entries.filter { $0.id != piece.id }.map { entry in
            standing.frames[entry.id].map { MobileAimSpan($0, isAcross: !isUpright).boundary(for: lifted) }
        }
        return .layoutRowTarget(
            LayoutRowTarget(edge: edge, rowID: row.id, index: index(at: position, among: boundaries)))
    }

    // MARK: - Actions - Measuring

    /// Before which of what it passes at `boundaries` a finger at `position`
    /// puts the piece. What isn't drawn, such as a button in a More menu, has
    /// none; the piece keeps to whichever drawn neighbour it is nearer.
    private func index(at position: CGFloat, among boundaries: [CGFloat?]) -> Int {
        let drawn = boundaries.enumerated().compactMap { number, boundary in
            boundary.map { (number: number, boundary: $0) }
        }
        guard let next = drawn.first(where: { $0.boundary >= position }) else { return (drawn.last?.number ?? -1) + 1 }
        guard let last = drawn.last(where: { $0.number < next.number }) else { return next.number }
        return position - last.boundary <= next.boundary - position ? last.number + 1 : next.number
    }

    private func frame(of line: MobileLayoutMap.Line) -> CGRect? {
        line.entries.compactMap { standing.frames[$0.id] }.reduce(nil) { $0?.union($1) ?? $1 }
    }

    /// Whether `y` lies well within a row, rather than between two lines.
    private func isWithin(_ line: MobileLayoutMap.Line, _ y: CGFloat) -> Bool {
        guard line.isRow, let frame = frame(of: line) else { return false }
        let edge = min(Self.rowEdge, frame.height * Self.rowEdgeShare)
        return y >= frame.minY + edge && y <= frame.maxY - edge
    }
}
