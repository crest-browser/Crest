import Foundation

extension MenuReplied {
    /// Only the menu that sent the choice reads its answer.
    @MainActor func apply(to state: CoreState) {}
}
