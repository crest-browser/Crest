import SwiftUI

/// A shell's own stage for a transient overlay, which plays the scrim's fade
/// and the card's motion on its own clock instead of SwiftUI's.
///
/// Where a shell sets one, the surface hands it the scrim and the card with
/// its controls and lays out nothing differently: the stage draws the scrim
/// where SwiftUI would, and carries the card along its motion from where
/// SwiftUI rests it, so SwiftUI draws nothing while either moves. Where no
/// shell sets one, SwiftUI animates both.
struct BrowserTransientStage {
    // MARK: - Types

    /// The ground the card floats on, as the surface would draw it.
    struct Scrim {
        let opacity: Double
        let allowsDismissal: Bool
        /// The part of the surface the ground leaves undimmed along each edge.
        let insets: EdgeInsets
        /// Whether the ground fades to each opacity it is given on its own
        /// curve, as the card grows, instead of taking the opacity at once.
        let fadesIn: Bool
        let reduceMotion: Bool
        let dismiss: () -> Void
    }

    /// The motion of the card and its controls, posed as
    /// ``BrowserTransientMotion`` poses it.
    struct CardMotion {
        let state: BrowserPeekMotionState?
        /// The size of the surface the card moves across.
        let containerSize: CGSize
        let reduceMotion: Bool
        let pace: BrowserPeekPace
    }

    /// A part of the card that takes presses: the stage lets presses
    /// anywhere else around the card through to the scrim.
    enum Part: Hashable {
        case controls
        case card
    }

    // MARK: - Static Variables

    /// The space the card's parts tell the stage where they stand in: the
    /// card and its controls as the stage lays them out.
    static let partSpaceName = "crest-transient-stage-card"

    // MARK: - Variables

    /// The scrim, laid over the whole surface.
    let scrim: @MainActor (Scrim) -> AnyView
    /// The card and its controls, laid out as given and carried along their
    /// motion.
    let card: @MainActor (AnyView, CardMotion) -> AnyView
}

extension EnvironmentValues {
    /// The shell's own stage for a transient overlay, or nil where SwiftUI
    /// animates the overlay itself.
    @Entry var browserTransientStage: BrowserTransientStage? = nil
    /// Told where a part of a card on the shell's stage that takes presses
    /// stands, in ``BrowserTransientStage/partSpaceName``, whenever it moves.
    /// Nil off a stage.
    @Entry var browserTransientStagePart: (@MainActor (BrowserTransientStage.Part, CGRect) -> Void)? = nil
}
