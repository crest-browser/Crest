import SwiftUI

/// Where each region stands in the editor, for a window of `size`.
struct BrowserLayoutEditorFrame {
    // MARK: - Types

    struct Zone {
        let edge: LayoutEdge
        let rect: CGRect
    }

    // MARK: - Variables

    let size: CGSize
    let leftWidth: CGFloat
    let rightWidth: CGFloat
    let topHeight: CGFloat
    let bottomHeight: CGFloat

    // MARK: - Initializers

    @MainActor
    init(plan: BrowserLayoutPlan, size: CGSize, primaryWidth: CGFloat, secondaryWidth: CGFloat) {
        self.size = size
        let primaryOnLeft = plan.primary?.edge != .trailing
        // Both sides stay on show to edit: in a window too narrow for them
        // and the page, each gives way in proportion to what it has above a
        // rail's width, whether or not the window shows it, and draws as a
        // rail when what is left is too narrow for its rows.
        let room = max(0, size.width - BrowserLayoutPlan.minimumPageWidth)
        let floor = CGFloat(LayoutEdge.railMinimumWidth)
        let primaryFloor = min(primaryWidth, floor)
        let secondaryFloor = min(secondaryWidth, floor)
        let above = primaryWidth - primaryFloor + secondaryWidth - secondaryFloor
        let spare = max(0, room - primaryFloor - secondaryFloor)
        let scale = primaryWidth + secondaryWidth > room && above > 0 ? min(1, spare / above) : 1
        let primaryWidth = primaryFloor + (primaryWidth - primaryFloor) * scale
        let secondaryWidth = secondaryFloor + (secondaryWidth - secondaryFloor) * scale
        let left = primaryOnLeft ? primaryWidth : secondaryWidth
        let right = primaryOnLeft ? secondaryWidth : primaryWidth
        leftWidth = plan.primary == nil && plan.secondary == nil ? 0 : left
        rightWidth = right
        topHeight = plan.top?.height ?? 0
        bottomHeight = plan.bottom?.height ?? 0
    }

    // MARK: - Actions - Reading

    func side(_ edge: HorizontalEdge) -> CGRect {
        edge == .leading
            ? CGRect(x: 0, y: 0, width: leftWidth, height: size.height)
            : CGRect(x: size.width - rightWidth, y: 0, width: rightWidth, height: size.height)
    }

    var top: CGRect {
        CGRect(x: leftWidth, y: 0, width: size.width - leftWidth - rightWidth, height: topHeight)
    }

    var bottom: CGRect {
        CGRect(
            x: leftWidth, y: size.height - bottomHeight, width: size.width - leftWidth - rightWidth,
            height: bottomHeight)
    }

    var page: CGRect {
        CGRect(
            x: leftWidth, y: topHeight, width: size.width - leftWidth - rightWidth,
            height: size.height - topHeight - bottomHeight)
    }

    /// The rect of the region along `edge`.
    func rect(of edge: LayoutEdge) -> CGRect {
        if edge == .top { return top }
        if edge == .bottom { return bottom }
        return side(edge == .trailing ? .trailing : .leading)
    }

    /// How far the tray stands in from the page's edges, which leaves the
    /// closed edges' grips their band.
    static let trayInset: CGFloat = 36

    /// The tray, resting where the page is.
    var tray: CGRect {
        page.insetBy(dx: Self.trayInset, dy: Self.trayInset)
    }

    /// The band along each closed edge, inside the page, that a piece
    /// dropped on opens.
    @MainActor
    func closedEdges(of layout: DeviceLayout) -> [Zone] {
        let open = Set(layout.regions.filter { $0.extent > 0 && ($0.edge.isSide || !$0.items.isEmpty) }.map(\.edge))
        let depth = Self.trayInset - 6
        return LayoutEdge.all.filter { !open.contains($0) }.map { edge in
            let rect: CGRect
            if edge == .top {
                rect = CGRect(
                    x: page.minX + depth, y: page.minY + 3, width: max(0, page.width - 2 * depth), height: depth)
            } else if edge == .bottom {
                rect = CGRect(
                    x: page.minX + depth, y: page.maxY - depth - 3, width: max(0, page.width - 2 * depth),
                    height: depth)
            } else if edge == .leading {
                rect = CGRect(
                    x: page.minX + 3, y: page.minY + depth, width: depth, height: max(0, page.height - 2 * depth))
            } else {
                rect = CGRect(
                    x: page.maxX - depth - 3, y: page.minY + depth, width: depth,
                    height: max(0, page.height - 2 * depth))
            }
            return Zone(edge: edge, rect: rect)
        }
    }
}
