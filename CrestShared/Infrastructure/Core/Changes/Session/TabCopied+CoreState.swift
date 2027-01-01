import Foundation

extension TabCopied: FollowedChange {
    /// The owner of the source's page follows this, and hands the core what
    /// the copy's page starts from.
    @MainActor func apply(to state: CoreState) {
        if state.workspaces[workspaceID]?.holdsOpen(tabID: copyTabID) == true {
            state.favicons.copy(sourceTabID, to: copyTabID, in: workspaceID)
        }
        state.touch(workspaceID)
    }
}
