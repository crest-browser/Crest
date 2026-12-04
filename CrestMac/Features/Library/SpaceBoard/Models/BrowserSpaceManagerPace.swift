import SwiftUI

/// How fast the Space manager's cards slide in: the share of their full
/// length the person chose, or the system's fade where motion is reduced.
/// The window's crossfade into the Space manager runs at every pace.
struct BrowserSpaceManagerPace: Equatable {
    // MARK: - Variables

    /// The share of its full length the cards' slide takes, from 0, where
    /// they lie in place from the start, to 1.
    let length: Double
    let reducesMotion: Bool

    /// Whether the cards lie in place from the start, with no slide.
    var isInstant: Bool { !reducesMotion && length <= 0 }

    /// The pace the person chose, as the device's appearance keeps it.
    @MainActor
    static func chosen(reducesMotion: Bool) -> BrowserSpaceManagerPace {
        BrowserSpaceManagerPace(
            length: BrowserDeviceAppearanceStore.shared.spaceManagerOpenLength, reducesMotion: reducesMotion)
    }

    // MARK: - Actions - Timing

    /// `animation` at this pace, its delay too: the fade where motion is
    /// reduced, and none where the cards lie in place from the start.
    func animation(_ animation: Animation) -> Animation? {
        if reducesMotion { return CrestMotion.reducedMotionFade }
        guard length > 0 else { return nil }
        return length >= 1 ? animation : animation.speed(1 / length)
    }
}
