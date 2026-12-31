import Foundation

extension LibraryDraftChanged {
    /// Only the window that opened this Library view reads its answer.
    @MainActor func apply(to state: CoreState) {}
}
