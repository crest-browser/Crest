import SwiftUI

/// Shakes what it modifies side to side each time it meets a boundary, the
/// way a field refuses what it was given: the address bar when a swipe meets
/// an end of the Space, the sidebar when it is dragged against its least
/// width. Reduce Motion keeps it still and leaves a haptic to say it.
struct CrestBoundaryShake: ViewModifier {
    // MARK: - Static Variables

    /// How far the first swing goes, in points; each after it goes less far.
    private static let reach: CGFloat = 10
    /// How long each of the shake's five swings takes.
    private static var swing: TimeInterval { CrestMotion.boundaryShakeTransition / 5 }

    // MARK: - Variables

    /// How many times it met the boundary; each new hit shakes it once.
    let hits: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: - Actions - Presentation

    func body(content: Content) -> some View {
        let reach = reduceMotion ? 0 : Self.reach
        let swing = Self.swing
        return content.keyframeAnimator(initialValue: CGFloat.zero, trigger: hits) { content, offset in
            content.offset(x: offset)
        } keyframes: { @Sendable _ in
            KeyframeTrack {
                CubicKeyframe(reach, duration: swing)
                CubicKeyframe(-reach * 0.8, duration: swing)
                CubicKeyframe(reach * 0.5, duration: swing)
                CubicKeyframe(-reach * 0.3, duration: swing)
                CubicKeyframe(0, duration: swing)
            }
        }
    }
}
