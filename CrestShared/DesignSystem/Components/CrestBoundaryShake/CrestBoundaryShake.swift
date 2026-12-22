import SwiftUI

/// Shakes what it modifies side to side each time it meets a boundary, the
/// way a field refuses what it was given: the address bar when a swipe meets
/// an end of the Space, the sidebar when it is dragged against its least
/// width. Reduce Motion keeps it still and leaves a haptic to say it.
struct CrestBoundaryShake: ViewModifier {
    // MARK: - Static Variables

    /// Where each of the shake's swings ends, in points: the first goes
    /// furthest, each after it less far, and the last comes home.
    static let swings: [CGFloat] = [10, -8, 5, -3, 0]
    /// How long each of the shake's swings takes.
    static var swing: TimeInterval { CrestMotion.boundaryShakeTransition / Double(swings.count) }

    // MARK: - Variables

    /// How many times it met the boundary; each new hit shakes it once.
    let hits: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: - Actions - Presentation

    func body(content: Content) -> some View {
        let swings = reduceMotion ? Self.swings.map { _ in CGFloat.zero } : Self.swings
        let swing = Self.swing
        return content.keyframeAnimator(initialValue: CGFloat.zero, trigger: hits) { content, offset in
            content.offset(x: offset)
        } keyframes: { @Sendable _ in
            KeyframeTrack {
                CubicKeyframe(swings[0], duration: swing)
                CubicKeyframe(swings[1], duration: swing)
                CubicKeyframe(swings[2], duration: swing)
                CubicKeyframe(swings[3], duration: swing)
                CubicKeyframe(swings[4], duration: swing)
            }
        }
    }
}
