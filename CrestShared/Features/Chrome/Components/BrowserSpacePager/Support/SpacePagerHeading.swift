import Observation
import SwiftUI

/// The Space the pager is on its way to, for chrome that stays in place over
/// it, such as the address field and the navigation buttons.
///
/// A slide to a Space the person chose selects that Space only once it has
/// landed. Chrome drawn for the selected Space would wear the Space it leaves
/// for the whole slide and then turn at once; drawn for this one, it turns as
/// the slide sets off and changes along its curve, as the pages and the
/// backdrop do.
@Observable
@MainActor
final class SpacePagerHeading {
    // MARK: - Variables

    /// The Space the pager is settling on, or the one mostly in view while a
    /// swipe holds it; nil while it rests, where the selected Space stands.
    private(set) var spaceID: UUID?
    @ObservationIgnored private var presentation: SpacePagerPresentation?

    // MARK: - Actions - Presentation

    func connect(_ presentation: SpacePagerPresentation?) {
        guard self.presentation !== presentation else { return }
        disconnect()
        self.presentation = presentation
        presentation?.observe(owner: self) { [weak self] in self?.receive($0) }
    }

    func disconnect() {
        presentation?.removeObserver(owner: self)
        presentation = nil
        spaceID = nil
    }

    private func receive(_ snapshot: SpacePagerPresentation.Snapshot) {
        let heading = Self.heading(of: snapshot)
        guard heading != spaceID else { return }
        // Turning with the slide's own curve, the chrome's colors arrive with
        // the page they belong to.
        withAnimation(snapshot.transition?.animation ?? SpacePagerSettlement.standardAnimation) {
            spaceID = heading
        }
    }

    private static func heading(of snapshot: SpacePagerPresentation.Snapshot) -> UUID? {
        if snapshot.phase == .settling { return snapshot.destinationID }
        guard snapshot.phase == .tracking, !snapshot.spaceIDs.isEmpty, snapshot.position.isFinite else { return nil }
        let index = Int(snapshot.position.rounded())
        return snapshot.spaceIDs[min(max(index, 0), snapshot.spaceIDs.count - 1)]
    }
}
