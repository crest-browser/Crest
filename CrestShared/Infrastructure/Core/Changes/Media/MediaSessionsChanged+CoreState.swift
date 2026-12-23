import Foundation

extension MediaSessionsChanged {
    @MainActor func apply(to state: CoreState) {
        state.mediaSessions = self
    }
}
