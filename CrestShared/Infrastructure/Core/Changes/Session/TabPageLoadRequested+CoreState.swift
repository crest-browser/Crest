import Foundation

extension TabPageLoadRequested: FollowedChange {
    /// The addressed page owner is the sole recipient.
    @MainActor func apply(to state: CoreState) {}
}
