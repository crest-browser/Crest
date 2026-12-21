import Foundation

extension LayoutTarget {
    // MARK: - Types

    /// Reads the edge a target lies along.
    @MainActor
    private struct EdgeReader: LayoutTargetVisitor {
        func layoutColumnTarget(_ value: LayoutColumnTarget) -> LayoutEdge? { value.edge }
        func layoutCornerTarget(_ value: LayoutCornerTarget) -> LayoutEdge? { nil }
        func layoutFieldTarget(_ value: LayoutFieldTarget) -> LayoutEdge? { nil }
        func layoutNewRowTarget(_ value: LayoutNewRowTarget) -> LayoutEdge? { value.edge }
        func layoutOpenEdgeTarget(_ value: LayoutOpenEdgeTarget) -> LayoutEdge? { value.edge }
        func layoutRowTarget(_ value: LayoutRowTarget) -> LayoutEdge? { value.edge }
        func layoutTrayTarget(_ value: LayoutTrayTarget) -> LayoutEdge? { nil }
    }

    // MARK: - Static Variables

    /// The tray, which takes the piece out of the layout.
    static let tray = LayoutTarget.layoutTrayTarget(LayoutTrayTarget())

    // MARK: - Variables

    /// The edge the target lies along, or nil for the tray, a corner and the
    /// address field.
    @MainActor var edge: LayoutEdge? { visit(with: EdgeReader()) }

    /// The corner the target is, or nil for any other.
    var corner: LayoutCorner? {
        guard case .layoutCornerTarget(let target) = self else { return nil }
        return target.corner
    }

    /// The address field the target puts a button in, or nil for any other.
    var field: UUID? {
        guard case .layoutFieldTarget(let target) = self else { return nil }
        return target.fieldID
    }

    // MARK: - Actions - Making

    /// Down the side along `edge`'s column, before the item at `index`.
    static func column(_ edge: LayoutEdge, index: Int) -> LayoutTarget {
        .layoutColumnTarget(LayoutColumnTarget(edge: edge, index: index))
    }

    /// Into the row `rowID` along `edge`, before the piece at `index`.
    static func row(_ edge: LayoutEdge, rowID: UUID, index: Int) -> LayoutTarget {
        .layoutRowTarget(LayoutRowTarget(edge: edge, rowID: rowID, index: index))
    }

    /// A new row of the bar along `edge`, before the row at `index`.
    static func newRow(_ edge: LayoutEdge, index: Int) -> LayoutTarget {
        .layoutNewRowTarget(LayoutNewRowTarget(edge: edge, index: index))
    }

    /// The edge along `edge` while it is closed, opened to hold the piece.
    static func openEdge(_ edge: LayoutEdge) -> LayoutTarget {
        .layoutOpenEdgeTarget(LayoutOpenEdgeTarget(edge: edge))
    }

    /// The corner `corner`, made one of its own if it isn't, before the
    /// piece at `index`.
    static func corner(_ corner: LayoutCorner, index: Int) -> LayoutTarget {
        .layoutCornerTarget(LayoutCornerTarget(corner: corner, index: index))
    }

    /// Among the buttons the address field `field` holds, at its start when
    /// `leads` or at its end, before the button at `index` of those there.
    static func field(_ field: UUID, leads: Bool, index: Int) -> LayoutTarget {
        .layoutFieldTarget(LayoutFieldTarget(fieldID: field, leads: leads, index: index))
    }
}
