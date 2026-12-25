import Foundation

extension SpaceDeletionBegan {
    // The pending operations themselves arrive in WorkspaceChanged.
    @MainActor func apply(to state: CoreState) {}
}
