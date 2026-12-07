import SwiftUI

/// Takes the Spaces the person chooses in the switcher for the touch pager,
/// which slides to each before the window selects it. The pager is a view, so
/// it hands this how to start a slide whenever what that depends on changes.
@MainActor
final class TouchSpacePagerChoices: SpacePagerChooser {
    // MARK: - Variables

    /// Starts the pager's slide to a Space, or answers false where it can't.
    var slideToSpace: (UUID) -> Bool = { _ in false }

    // MARK: - Actions - Choosing

    func slide(to spaceID: UUID) -> Bool {
        slideToSpace(spaceID)
    }

    /// Next and Previous Space reach the core directly on touch devices.
    func slide(_ direction: AdjacentDirection) -> Bool {
        false
    }

    func finishSettling() {}
}
