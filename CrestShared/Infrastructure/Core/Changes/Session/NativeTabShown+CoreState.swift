import Foundation

extension NativeTabShown {
    /// Only the window that asked to show this document consumes the reply.
    @MainActor func apply(to state: CoreState) {}
}
