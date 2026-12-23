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
    /// How wide each side stands: as far as its edge reaches while its
    /// handle is dragged.
    let leftWidth: CGFloat
    let rightWidth: CGFloat
    /// How wide each side's pieces lay out: the whole columns its dragged
    /// edge has room for, or the side's width.
    let leftContent: CGFloat
    let rightContent: CGFloat
    let topHeight: CGFloat
    let bottomHeight: CGFloat
    /// What holds each corner where its side and its bar are both open.
    let owners: [LayoutCorner: LayoutCornerOwner]

    // MARK: - Initializers

    /// `plan`'s regions in a window `size` large, its sides' pieces laid
    /// out `primaryWidth` and `secondaryWidth` wide, and the edge `dragged`
    /// as deep as the pointer has taken it.
    @MainActor
    init(
        plan: BrowserLayoutPlan, size: CGSize, primaryWidth: CGFloat, secondaryWidth: CGFloat,
        dragged: BrowserLayoutEdgeDrag? = nil
    ) {
        let reach = { (edge: LayoutEdge?) in edge != nil && dragged?.edge == edge ? dragged?.reach : nil }
        self.size = size
        let primaryOnLeft = plan.primary?.edge != .trailing
        let primaryReach = reach(plan.primary?.region.edge) ?? primaryWidth
        let secondaryReach = reach(plan.secondary?.region.edge) ?? secondaryWidth
        // Both sides stay on show to edit: in a window too narrow for them
        // and the page, each gives way in proportion to what it has above a
        // rail's width, whether or not the window shows it, and draws as a
        // rail when what is left is too narrow for its rows.
        let room = max(0, size.width - BrowserLayoutPlan.minimumPageWidth)
        let floor = CGFloat(LayoutEdge.railMinimumWidth)
        let above = max(0, primaryReach - floor) + max(0, secondaryReach - floor)
        let spare = max(0, room - min(primaryReach, floor) - min(secondaryReach, floor))
        let scale = primaryReach + secondaryReach > room && above > 0 ? min(1, spare / above) : 1
        func given(_ width: CGFloat) -> CGFloat {
            min(width, floor) + max(0, width - floor) * scale
        }
        let primary = (given(primaryReach), min(given(primaryWidth), given(primaryReach)))
        let secondary = (given(secondaryReach), min(given(secondaryWidth), given(secondaryReach)))
        let left = primaryOnLeft ? primary : secondary
        let right = primaryOnLeft ? secondary : primary
        let hasSides = plan.primary != nil || plan.secondary != nil
        leftWidth = hasSides ? left.0 : 0
        leftContent = hasSides ? left.1 : 0
        rightWidth = right.0
        rightContent = right.1
        topHeight = reach(.top) ?? plan.top?.height ?? 0
        bottomHeight = reach(.bottom) ?? plan.bottom?.height ?? 0
        var owners: [LayoutCorner: LayoutCornerOwner] = [:]
        for corner in LayoutCorner.all {
            guard plan.side(along: corner.side) != nil, plan.bar(along: corner.bar) != nil else { continue }
            owners[corner] = plan.corner(corner).owner
        }
        self.owners = owners
    }

    // MARK: - Actions - Reading

    /// The side along `edge`, short of the corners its bars or corners of
    /// their own take.
    func side(_ edge: HorizontalEdge) -> CGRect {
        let layoutEdge: LayoutEdge = edge == .leading ? .leading : .trailing
        let minY = takes(LayoutCorner.at(side: layoutEdge, bar: .top)) ? topHeight : 0
        let maxY = size.height - (takes(LayoutCorner.at(side: layoutEdge, bar: .bottom)) ? bottomHeight : 0)
        return edge == .leading
            ? CGRect(x: 0, y: minY, width: leftWidth, height: maxY - minY)
            : CGRect(x: size.width - rightWidth, y: minY, width: rightWidth, height: maxY - minY)
    }

    /// Where the side along `edge` lays out its pieces: from the window's
    /// edge, as wide as the whole columns its edge has room for.
    func sideContent(_ edge: HorizontalEdge) -> CGRect {
        let rect = side(edge)
        let width = edge == .leading ? leftContent : rightContent
        return CGRect(
            x: edge == .leading ? rect.minX : rect.maxX - width, y: rect.minY, width: width, height: rect.height)
    }

    var top: CGRect { bar(.top, y: 0, height: topHeight) }

    var bottom: CGRect { bar(.bottom, y: size.height - bottomHeight, height: bottomHeight) }

    /// The bar along `edge`: between the sides, and over a side whose corner
    /// it runs across.
    private func bar(_ edge: LayoutEdge, y: CGFloat, height: CGFloat) -> CGRect {
        let minX = owners[LayoutCorner.at(side: .leading, bar: edge)] == .bar ? 0 : leftWidth
        let maxX = size.width - (owners[LayoutCorner.at(side: .trailing, bar: edge)] == .bar ? 0 : rightWidth)
        return CGRect(x: minX, y: y, width: maxX - minX, height: height)
    }

    /// Whether the side gives `corner` to its bar or to the corner itself.
    func takes(_ corner: LayoutCorner) -> Bool {
        owners[corner]?.takesFromSide ?? false
    }

    /// The square where `corner`'s side and bar meet, as wide as the side
    /// and as tall as the bar.
    func rect(of corner: LayoutCorner) -> CGRect {
        let isLeading = corner.side == .leading
        let isTop = corner.bar == .top
        return CGRect(
            x: isLeading ? 0 : size.width - rightWidth, y: isTop ? 0 : size.height - bottomHeight,
            width: isLeading ? leftWidth : rightWidth, height: isTop ? topHeight : bottomHeight)
    }

    /// Where the handle of the region along `edge` stands: in the middle of the
    /// region's inner edge.
    func handle(along edge: LayoutEdge) -> CGPoint {
        let rect = rect(of: edge)
        return edge.isSide
            ? CGPoint(x: edge == .leading ? rect.maxX : rect.minX, y: rect.midY)
            : CGPoint(x: rect.midX, y: edge == .top ? rect.maxY : rect.minY)
    }

    /// Where `corner`'s handle stands: the inner tip of the corner, where
    /// the side's inner edge meets the bar's.
    func handle(of corner: LayoutCorner) -> CGPoint {
        let rect = rect(of: corner)
        return CGPoint(
            x: corner.side == .leading ? rect.maxX : rect.minX, y: corner.bar == .top ? rect.maxY : rect.minY)
    }

    /// The corners where a side and a bar are both open, which their
    /// handles give to one or the other, or to the corner itself.
    var handledCorners: [LayoutCorner] {
        LayoutCorner.all.filter { owners[$0] != nil }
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

    /// How far the page's place stands in from the regions round it, as
    /// the window frames its page.
    static let pageInset: CGFloat = CrestSpacing.small
    /// How far the editor's controls stand in from the page's place, and in
    /// a window narrower than `roomy`.
    static let roomyInset: CGFloat = 32
    static let tightInset: CGFloat = 24
    static let roomy: CGFloat = 1100
    static let gripDepth: CGFloat = 28

    /// The band round the editor's controls, inside the page, that holds
    /// each closed edge's grip in its middle.
    var band: CGFloat {
        Self.pageInset + (size.width < Self.roomy ? Self.tightInset : Self.roomyInset)
    }

    /// The editor's controls, standing straight on the page's place, clear
    /// of the band round them. A piece dropped here leaves the layout.
    var tray: CGRect {
        page.shrunk(by: band)
    }

    /// The middle of the band along `edge`, where its grip stands.
    func bandCenter(along edge: LayoutEdge) -> CGPoint {
        let inset = band / 2
        if edge == .top { return CGPoint(x: page.midX, y: page.minY + inset) }
        if edge == .bottom { return CGPoint(x: page.midX, y: page.maxY - inset) }
        if edge == .leading { return CGPoint(x: page.minX + inset, y: page.midY) }
        return CGPoint(x: page.maxX - inset, y: page.midY)
    }

    /// The grip along each closed edge, in the band round the tray, that a
    /// piece dropped on opens.
    @MainActor
    func closedEdges(of layout: DeviceLayout) -> [Zone] {
        let open = Set(layout.regions.filter { $0.extent > 0 && ($0.edge.isSide || !$0.items.isEmpty) }.map(\.edge))
        return LayoutEdge.all.filter { !open.contains($0) }.map { edge in
            let center = bandCenter(along: edge)
            let size =
                edge.isSide
                ? CGSize(width: Self.gripDepth, height: tray.height)
                : CGSize(width: tray.width, height: Self.gripDepth)
            return Zone(
                edge: edge,
                rect: CGRect(
                    x: center.x - size.width / 2, y: center.y - size.height / 2, width: size.width,
                    height: size.height))
        }
    }
}
