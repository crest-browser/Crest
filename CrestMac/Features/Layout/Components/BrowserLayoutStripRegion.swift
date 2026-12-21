import SwiftUI

/// Makes a strip's scrolling line of open tabs a holder of the window's
/// shared carry: it names the strip to the chips it draws, which register
/// through it, and tells the carry where it shows them and how far they
/// scroll while a lift holds them still.
struct BrowserLayoutStripRegion: ViewModifier {
    // MARK: - Variables

    /// How the strip lays its chips out: across a bar or down a rail.
    let arrangement: CarryArrangement
    /// The room between two chips along the strip.
    let spacing: CGFloat
    /// How long a chip carried in from elsewhere stands along the strip.
    let arrivingLength: CGFloat
    let space: SpaceModel
    let reorder: BrowserSidebarReorderContext
    /// Whether the strip takes part in the carry: the shown Space's page,
    /// outside the editor.
    let isActive: Bool

    /// The strip, as the core names the holder of its rows, and the scroll
    /// viewport they show through.
    @State private var id = UUID()

    // MARK: - Actions - Presentation

    func body(content: Content) -> some View {
        let state = reorder.state
        let isActive = isActive
        content
            .environment(
                \.browserLayoutStripHolder,
                BrowserLayoutStripHolder(
                    id: id, arrangement: arrangement, spacing: spacing, arrivingLength: arrivingLength, space: space,
                    reorder: reorder, isActive: isActive)
            )
            .onGeometryChange(for: CGRect?.self) { proxy in
                isActive ? proxy.frame(in: BrowserSidebarReorderSpace.globalSpace) : nil
            } action: { frame in
                guard let frame else {
                    state.removeScrollRegion(for: id)
                    return
                }
                state.register(scrollRegionFrame: frame, for: id)
            }
            // The chips scroll under a lift that holds them still.
            .onScrollGeometryChange(for: CGPoint.self) {
                $0.contentOffset
            } action: { old, new in
                state.scrollableContentDidMove(in: id, by: CGSize(width: old.x - new.x, height: old.y - new.y))
            }
            .onDisappear { state.removeScrollRegion(for: id) }
    }
}
