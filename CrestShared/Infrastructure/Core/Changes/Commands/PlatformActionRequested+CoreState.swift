import Foundation

extension PlatformActionRequested {
    /// The Mac performs platform actions once it adopts core-run commands.
    @MainActor func apply(to state: CoreState) {}
}
