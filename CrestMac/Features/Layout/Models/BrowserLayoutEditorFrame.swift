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
        // and the page, each gives way in proportion, down to a rail's width,
        // whether or not the window shows it.
        let room = max(0, size.width - BrowserLayoutPlan.minimumPageWidth)
        let wanted = primaryWidth + secondaryWidth
        let scale = wanted > room && wanted > 0 ? room / wanted : 1
        let floor = CGFloat(LayoutEdge.railMinimumWidth)
        let primaryWidth = max(min(primaryWidth, floor), primaryWidth * scale)
        let secondaryWidth = max(min(secondaryWidth, floor), secondaryWidth * scale)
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

    /// Where a piece dropped opens each closed edge.
    @MainActor
    func closedEdges(of plan: BrowserLayoutPlan) -> [Zone] {
        let open = Set(
            plan.layout.regions.filter { $0.extent > 0 && ($0.edge.isSide || !$0.items.isEmpty) }.map(\.edge))
        let depth: CGFloat = 36
        return LayoutEdge.all.filter { !open.contains($0) }.map { edge in
            let rect: CGRect
            if edge == .top {
                rect = CGRect(x: page.minX + 60, y: page.minY + 6, width: max(0, page.width - 120), height: depth)
            } else if edge == .bottom {
                rect = CGRect(
                    x: page.minX + 60, y: page.maxY - depth - 6, width: max(0, page.width - 120), height: depth)
            } else if edge == .leading {
                rect = CGRect(x: leftWidth + 6, y: page.minY + 60, width: depth, height: max(0, page.height - 120))
            } else {
                rect = CGRect(
                    x: size.width - rightWidth - depth - 6, y: page.minY + 60, width: depth,
                    height: max(0, page.height - 120))
            }
            return Zone(edge: edge, rect: rect)
        }
    }
}
