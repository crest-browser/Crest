import Foundation

extension LayoutTarget {
    // MARK: - Types

    /// Reads the edge a target lies along.
    @MainActor
    private struct EdgeReader: LayoutTargetVisitor {
        func layoutColumnTarget(_ value: LayoutColumnTarget) -> LayoutEdge? { value.edge }
        func layoutCornerHandleTarget(_ value: LayoutCornerHandleTarget) -> LayoutEdge? { nil }
        func layoutCornerTarget(_ value: LayoutCornerTarget) -> LayoutEdge? { nil }
        func layoutFieldTarget(_ value: LayoutFieldTarget) -> LayoutEdge? { nil }
        func layoutGroupTarget(_ value: LayoutGroupTarget) -> LayoutEdge? { nil }
        func layoutLineTarget(_ value: LayoutLineTarget) -> LayoutEdge? { value.edge }
        func layoutNewRowTarget(_ value: LayoutNewRowTarget) -> LayoutEdge? { value.edge }
        func layoutOpenEdgeTarget(_ value: LayoutOpenEdgeTarget) -> LayoutEdge? { value.edge }
        func layoutRowTarget(_ value: LayoutRowTarget) -> LayoutEdge? { value.edge }
        func layoutTrayTarget(_ value: LayoutTrayTarget) -> LayoutEdge? { nil }
    }

    /// Reads the corner a target is, in it or on its handle.
    @MainActor
    private struct CornerReader: LayoutTargetVisitor {
        func layoutColumnTarget(_ value: LayoutColumnTarget) -> LayoutCorner? { nil }
        func layoutCornerHandleTarget(_ value: LayoutCornerHandleTarget) -> LayoutCorner? { value.corner }
        func layoutCornerTarget(_ value: LayoutCornerTarget) -> LayoutCorner? { value.corner }
        func layoutFieldTarget(_ value: LayoutFieldTarget) -> LayoutCorner? { nil }
        func layoutGroupTarget(_ value: LayoutGroupTarget) -> LayoutCorner? { nil }
        func layoutLineTarget(_ value: LayoutLineTarget) -> LayoutCorner? { nil }
        func layoutNewRowTarget(_ value: LayoutNewRowTarget) -> LayoutCorner? { nil }
        func layoutOpenEdgeTarget(_ value: LayoutOpenEdgeTarget) -> LayoutCorner? { nil }
        func layoutRowTarget(_ value: LayoutRowTarget) -> LayoutCorner? { nil }
        func layoutTrayTarget(_ value: LayoutTrayTarget) -> LayoutCorner? { nil }
    }

    // MARK: - Static Variables

    /// The tray, which takes the piece out of the layout.
    static let tray = LayoutTarget.layoutTrayTarget(LayoutTrayTarget())

    // MARK: - Variables

    /// The edge the target lies along, or nil for the tray, a corner, a group
    /// and the address field.
    @MainActor var edge: LayoutEdge? { visit(with: EdgeReader()) }

    /// The corner the target is, in it or on its handle, or nil for any
    /// other.
    @MainActor var corner: LayoutCorner? { visit(with: CornerReader()) }

    /// The address field the target puts a button in, or nil for any other.
    var field: UUID? {
        guard case .layoutFieldTarget(let target) = self else { return nil }
        return target.fieldID
    }

    // MARK: - Actions - Making

    /// Down the side along `edge`'s column, before the item at `index`, on a
    /// line of its own with its leading edge at `column` where it names one.
    static func column(_ edge: LayoutEdge, index: Int, column: Int? = nil) -> LayoutTarget {
        .layoutColumnTarget(LayoutColumnTarget(edge: edge, index: index, column: column))
    }

    /// Down the side along `edge`, beside the item `itemID` on its line, the
    /// pointer over the column `over` and the piece's leading edge at
    /// `column`; or before the item at `index`, where that line has no room.
    static func line(
        _ edge: LayoutEdge, beside itemID: UUID, index: Int, column: Int, over: Int
    ) -> LayoutTarget {
        .layoutLineTarget(LayoutLineTarget(edge: edge, itemID: itemID, index: index, column: column, over: over))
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

    /// The handle of the corner `corner`, made one of its own, after
    /// whatever it holds then.
    static func cornerHandle(_ corner: LayoutCorner) -> LayoutTarget {
        .layoutCornerHandleTarget(LayoutCornerHandleTarget(corner: corner))
    }

    /// In a group with the button or buttons of the piece `piece`, before the
    /// one at `index`, the group divided as `split` says.
    static func group(_ piece: UUID, index: Int, split: LayoutSplit) -> LayoutTarget {
        .layoutGroupTarget(LayoutGroupTarget(pieceID: piece, index: index, split: split))
    }

    /// Among the buttons the address field `field` holds, at its start when
    /// `leads` or at its end, before the button at `index` of those there.
    static func field(_ field: UUID, leads: Bool, index: Int) -> LayoutTarget {
        .layoutFieldTarget(LayoutFieldTarget(fieldID: field, leads: leads, index: index))
    }
}
