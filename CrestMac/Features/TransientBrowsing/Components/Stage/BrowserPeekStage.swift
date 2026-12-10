import SwiftUI

/// A Peek's own stage, which plays the scrim's fade and the card's motion
/// with Core Animation instead of SwiftUI, so neither waits on the app's
/// frame clock and nothing in the card is drawn again while it moves.
///
/// The card's spring is posed across the surface the scrim covers, so the
/// card finds where it stands on that surface through the scrim's view.
@MainActor
final class BrowserPeekStage {
    // MARK: - Variables

    /// The scrim's view, which covers the whole surface the card moves
    /// across.
    weak var ground: BrowserPeekGroundView? {
        didSet { card?.play() }
    }
    /// The card's view.
    weak var card: BrowserPeekCardView?

    /// The stage as the shared surface takes it.
    private(set) lazy var transientStage = BrowserTransientStage(
        scrim: { [unowned self] scrim in
            AnyView(BrowserPeekGround(stage: self, scrim: scrim))
        },
        card: { [unowned self] content, motion in
            AnyView(BrowserPeekCard(stage: self, content: content, motion: motion))
        })
}
