import SwiftUI

/// Tracks the pointer's hover across a surface over the window, as AppKit
/// sees it (``BrowserSurfaceHoverTrackingView``): the sidebar, or a bar or
/// side that hides until pointed at.
struct BrowserSurfaceHoverTracker: NSViewRepresentable {
    // MARK: - Variables

    var isRevealedByPointer = false
    /// Whether the surface's edge is being dragged to resize it.
    var isResizing = false
    /// How much of the tracker, along `exitEdge`, lies over the page beside
    /// the surface rather than over the surface itself.
    var exitMargin: CGFloat = 0
    var exitEdge: HorizontalEdge = .trailing
    /// The window's edge the surface hides off, for one that comes and goes
    /// with the pointer: a pointer that leaves the window through it keeps
    /// the surface out while it stays out.
    var hidingEdge: Edge?
    /// How long a surface the pointer brought out takes to come all the way
    /// out.
    var revealHold: Duration = .zero
    let onHoverChange: @MainActor @Sendable (Bool) -> Void

    // MARK: - Actions - Representation

    func makeNSView(context: Context) -> BrowserSurfaceHoverTrackingView {
        BrowserSurfaceHoverTrackingView(onHoverChange: onHoverChange)
    }

    func updateNSView(_ view: BrowserSurfaceHoverTrackingView, context: Context) {
        let layoutDirection = context.environment.layoutDirection
        view.onHoverChange = onHoverChange
        view.hidingEdge = hidingEdge.map { rectEdge($0, in: layoutDirection) }
        view.revealHold = revealHold
        view.isRevealedByPointer = isRevealedByPointer
        view.isResizing = isResizing
        view.setExitMargin(exitMargin, on: rectEdge(exitEdge == .leading ? .leading : .trailing, in: layoutDirection))
        view.schedulePointerRefresh()
    }

    /// AppKit keeps its coordinates left to right and bottom to top whatever
    /// the layout direction, so a leading or trailing edge is resolved to a
    /// side here, and the top is the view's largest y.
    private func rectEdge(_ edge: Edge, in layoutDirection: LayoutDirection) -> CGRectEdge {
        if edge == .top { return .maxYEdge }
        if edge == .bottom { return .minYEdge }
        return (edge == .trailing) == (layoutDirection == .leftToRight) ? .maxXEdge : .minXEdge
    }
}
