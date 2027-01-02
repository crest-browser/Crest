import Foundation

// Apple manages its own credential store.
extension PasswordsChanged {
    @MainActor func apply(to state: CoreState) {}
}
