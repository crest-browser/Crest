import Foundation

/// The content blocking each Space of a workspace applies: the device's, the
/// same in every Space.
struct BrowserContentBlockingSessionState: Equatable, Sendable {
    let spaceIDs: Set<UUID>
    let policy: ContentBlockingPolicy

    @MainActor
    init(workspace: WorkspaceModel?, policy: ContentBlockingPolicy) {
        spaceIDs = workspace?.spaces.ids ?? []
        self.policy = spaceIDs.isEmpty ? .off : policy
    }
}
