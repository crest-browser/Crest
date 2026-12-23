import SwiftUI

/// Where the grip that moves a group whole stands in the layout editor: on the
/// line of the ring round the group, as a piece's grabbers do, by the middle
/// of the first of its edges with room for one. Across a row that is over the
/// group, under it, or at one of its ends; down a rail, whose pieces stand too
/// close for one between them, the side toward the page or the other. It never
/// meets the handle of a bar, a side or a corner, or the group's remove badge,
/// nor stands over a button. A group with no such room has it just past the end
/// of an edge, and keeps the pointer on its `way` there.
struct BrowserLayoutEditorGroupGrip {
    // MARK: - Static Variables

    /// The longest it draws, and the shortest.
    private static let length: CGFloat = 24
    private static let least = BrowserLayoutEditorGrip.least
    /// How far round it a press takes it.
    private static let reach: CGFloat = 4

    // MARK: - Variables

    /// Where it draws.
    let frame: CGRect
    /// Where a press takes it: round it, and as far as the group's edge, so the
    /// pointer reaches it without leaving the group.
    let hitRect: CGRect
    /// The group and the grip with what lies between them and a little round
    /// them, which the pointer crosses from one to the other.
    let way: CGRect

    // MARK: - Initializers

    /// The grip of the group at `placement`, ringed along `ring`, on a canvas
    /// `canvas` large: out of the presses of `handles`, and clear of `pieces`.
    /// Nil where the canvas has no room for it at all.
    @MainActor
    init?(
        of placement: BrowserLayoutEditorFrames.Placement, ring: CGRect, on canvas: CGSize, handles: [CGRect],
        pieces: [CGRect]
    ) {
        let group = placement.frame
        let isAcross = placement.form.isAcross
        let facesTrailing = group.midX < canvas.width / 2
        let edges: [CGRectEdge] =
            isAcross
            ? [.minYEdge, .maxYEdge, .minXEdge, .maxXEdge]
            : facesTrailing ? [.maxXEdge, .minXEdge] : [.minXEdge, .maxXEdge]
        let taken = pieces + handles.map { $0.insetBy(dx: -Self.reach, dy: -Self.reach) }
        for past in [0, max(canvas.width, canvas.height)] {
            for edge in edges {
                guard
                    let frame = Self.frame(
                        along: edge, of: group, ring: ring, past: past, in: CGRect(origin: .zero, size: canvas),
                        clearOf: taken)
                else { continue }
                // Between two pieces of a row it takes no press of the next.
                let outward = isAcross && Self.isUpright(edge) ? 0 : Self.reach
                let depth = Self.outset(of: ring, round: group) + outward
                self.frame = frame
                hitRect =
                    frame.insetBy(
                        dx: Self.isUpright(edge) ? -outward : -Self.reach,
                        dy: Self.isUpright(edge) ? -Self.reach : -outward
                    ).divided(atDistance: depth, from: edge).slice
                way = group.union(hitRect).insetBy(dx: -Self.reach, dy: -Self.reach)
                return
            }
        }
        return nil
    }

    // MARK: - Actions - Measuring

    /// Where the grip draws along `edge` of `group`, as near its middle as
    /// `taken` lets it and as long as it can, reaching at the most `past` the
    /// ends of the edge; nil where that leaves it too short, or `canvas` ends
    /// before it.
    @MainActor
    private static func frame(
        along edge: CGRectEdge, of group: CGRect, ring: CGRect, past: CGFloat, in canvas: CGRect,
        clearOf taken: [CGRect]
    ) -> CGRect? {
        let isUpright = isUpright(edge)
        let thickness = BrowserLayoutEditorGrabber.hoverThickness
        let outset = outset(of: ring, round: group)
        let ends = outset + BrowserLayoutEditorCanvas.handleClearance - past
        let strip = group.insetBy(dx: -outset, dy: -outset).divided(atDistance: thickness, from: edge).slice
            .insetBy(dx: isUpright ? 0 : ends, dy: isUpright ? ends : 0)
        let room = strip.intersection(canvas)
        // Whole within the canvas, but for what rounding leaves.
        guard (isUpright ? room.width : room.height) > thickness - 0.5 else { return nil }
        let run = { (rect: CGRect) in isUpright ? (rect.minY, rect.maxY) : (rect.minX, rect.maxX) }
        let (first, last) = run(room)
        let middle = isUpright ? group.midY : group.midX
        // What `taken` leaves of the strip, and the grip in each part of it.
        var starts = [first]
        var stops: [CGFloat] = []
        for (start, stop) in taken.filter(room.intersects).map(run).sorted(by: { $0.0 < $1.0 }) {
            stops.append(start)
            starts.append(max(stop, starts.last ?? stop))
        }
        stops.append(last)
        let spots = zip(starts, stops).compactMap { start, stop -> (start: CGFloat, length: CGFloat)? in
            let length = min(length, stop - start)
            guard length >= least else { return nil }
            return (min(max(middle - length / 2, start), stop - length), length)
        }
        guard
            let spot = spots.min(by: { one, other in
                guard one.length == other.length else { return one.length > other.length }
                return abs(one.start + one.length / 2 - middle) < abs(other.start + other.length / 2 - middle)
            })
        else { return nil }
        return isUpright
            ? CGRect(x: room.minX, y: spot.start, width: thickness, height: spot.length)
            : CGRect(x: spot.start, y: room.minY, width: spot.length, height: thickness)
    }

    /// How far the far side of a grip on the line of `ring` stands from
    /// `group`.
    @MainActor
    private static func outset(of ring: CGRect, round group: CGRect) -> CGFloat {
        (ring.width - group.width) / 2 + BrowserLayoutEditorGrabber.hoverThickness / 2
    }

    /// Whether `edge` runs up and down, at a side of the group.
    private static func isUpright(_ edge: CGRectEdge) -> Bool {
        edge == .minXEdge || edge == .maxXEdge
    }
}
