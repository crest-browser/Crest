import Foundation

extension TransientWindowClosed: FollowedChange {
    /// What shows the Quick Window or Peek follows this change and takes it
    /// off screen.
    @MainActor func apply(to state: CoreState) {}
}
