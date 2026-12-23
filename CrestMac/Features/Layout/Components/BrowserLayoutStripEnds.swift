import SwiftUI

/// Fades a scrolling strip's ends where more of it runs past them, along a
/// bar or down a rail, so a chip an end cuts reads as one that goes on.
struct BrowserLayoutStripEnds: ViewModifier {
    // MARK: - Types

    /// Which ends of the strip have more of it past them.
    private struct Overflow: Equatable {
        var leading = false
        var trailing = false
    }

    // MARK: - Static Variables

    /// How far into the strip an end fades.
    private static let fadeLength: CGFloat = 16

    // MARK: - Variables

    /// Whether the strip runs across a bar rather than down a rail.
    let isAcross: Bool

    @State private var overflow = Overflow()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection

    // MARK: - Actions - Drawing

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: Overflow.self) { geometry in
                // Counted from the left, while the ends stand by the reading.
                let visible = geometry.visibleRect.mirrored(
                    in: geometry.contentSize.width, reading: layoutDirection)
                let length = isAcross ? geometry.contentSize.width : geometry.contentSize.height
                return Overflow(
                    leading: (isAcross ? visible.minX : visible.minY) > 0.5,
                    trailing: (isAcross ? visible.maxX : visible.maxY) < length - 0.5)
            } action: { _, overflow in
                withAnimation(CrestMotion.surface.unlessReducingMotion(reduceMotion)) { self.overflow = overflow }
            }
            .mask {
                (isAcross ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))) {
                    end(fades: overflow.leading, toward: isAcross ? .leading : .top)
                    Rectangle()
                    end(fades: overflow.trailing, toward: isAcross ? .trailing : .bottom)
                }
            }
    }

    /// One end of the mask: clear at the strip's edge, where it fades, and
    /// whole where nothing runs past it.
    private func end(fades: Bool, toward edge: UnitPoint) -> some View {
        let inward = UnitPoint(x: 1 - edge.x, y: 1 - edge.y)
        return ZStack {
            LinearGradient(colors: [.clear, .black], startPoint: edge, endPoint: inward)
                .flipsForRightToLeftLayoutDirection(true)
            Rectangle().opacity(fades ? 0 : 1)
        }
        .frame(width: isAcross ? Self.fadeLength : nil, height: isAcross ? nil : Self.fadeLength)
    }
}
