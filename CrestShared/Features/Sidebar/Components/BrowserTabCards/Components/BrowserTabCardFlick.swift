import SwiftUI

/// Closes a tab by flicking its card up. The card follows the finger and fades
/// on the way: let go far enough or fast enough it is gone, and else it springs
/// back. With Reduce Motion it fades where it is.
///
/// A group's and a split's card hold more than one tab, so neither takes it.
struct BrowserTabCardFlick: ViewModifier {
    // MARK: - Types

    /// What a finger that moves a card up does.
    enum Phase {
        /// The card is `distance` above its place.
        case moved(CGFloat)
        /// The finger let go of the card there, moving up at `speed` points a
        /// second.
        case ended(distance: CGFloat, speed: CGFloat)
        case cancelled
    }

    // MARK: - Static Variables

    /// The share of a card's height it has to travel to close its tab.
    private static let closingShare: CGFloat = 1 / 3
    /// How fast a finger lets go in a flick that closes the tab wherever the
    /// card is, in points a second.
    private static let closingSpeed: CGFloat = 900

    // MARK: - Variables

    /// The tab the card stands for, or nil where a flick closes nothing.
    let tabID: UUID?
    let context: BrowserSidebarListContext
    /// The card's height.
    let height: CGFloat

    @Environment(BrowserSidebarInteractionState.self) private var sidebarInteraction: BrowserSidebarInteractionState?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// How far above its place the card is.
    @State private var distance: CGFloat = 0

    private var canClose: Bool {
        guard context.isCurrentAndUnlocked, !context.isPicking, let tab = tabID.flatMap(context.space.shownTab) else {
            return false
        }
        return !tab.placement.isDurable
    }

    // MARK: - Actions - Presentation

    func body(content: Content) -> some View {
        content
            .opacity(1 - min(distance / height, 1))
            .offset(y: reduceMotion ? 0 : -distance)
            .modifier(
                BrowserPlatformCardFlickModifier(
                    isEnabled: tabID != nil,
                    // An open menu, a lifted card and a name being edited keep
                    // the finger.
                    mayBegin: { canClose && sidebarInteraction?.isWorkedInByTouch != true },
                    changed: change)
            )
            .onDisappear(perform: rest)
    }

    // MARK: - Actions - Moving

    private func change(_ phase: Phase) {
        switch phase {
        case .moved(let distance):
            if let tabID { sidebarInteraction?.beginFlicking(tabID) }
            self.distance = max(distance, 0)
        case .ended(let distance, let speed):
            // The release that ends a flick opens nothing.
            sidebarInteraction?.sidebarReorderState.suppressActivation()
            if distance > height * Self.closingShare || speed > Self.closingSpeed {
                close()
            } else {
                settle()
            }
        case .cancelled:
            settle()
        }
    }

    /// Brings the card back to its place.
    private func settle() {
        withAnimation(reduceMotion ? CrestMotion.reducedMotionFade : CrestMotion.dragReorder) {
            distance = 0
        } completion: {
            // Another finger may have taken the card on its way back.
            if distance == 0 { rest() }
        }
    }

    /// Tells the list that the card is no longer on its way.
    private func rest() {
        if let tabID { sidebarInteraction?.endFlicking(tabID) }
    }

    /// Takes the card the rest of the way, and then closes its tab as the X
    /// does. A tab that stays all the same has its card come back.
    private func close() {
        withAnimation(reduceMotion ? CrestMotion.reducedMotionFade : CrestMotion.dismissal) {
            distance = height
        } completion: {
            guard canClose, let tabID else { return settle() }
            context.closeTab(tabID, matching: context.assignment)
            if context.space.shownTab(tabID) != nil { settle() }
        }
    }
}
