import Foundation

extension TransientWindowChanged {
    /// What shows a Quick Window or Peek holds what it asked the core for, so
    /// the read model keeps nothing.
    @MainActor func apply(to state: CoreState) {}
}
