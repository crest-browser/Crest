import Foundation

extension HeldRecentTabsChanged: FollowedChange {
    /// The window's switcher shows the held tabs; the read model keeps nothing.
    @MainActor func apply(to state: CoreState) {}
}
