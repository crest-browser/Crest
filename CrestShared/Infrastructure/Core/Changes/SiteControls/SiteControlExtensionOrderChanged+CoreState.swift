import Foundation

extension SiteControlExtensionOrderChanged {
    /// The core publishes the order whole.
    @MainActor func apply(to state: CoreState) {
        state.siteControlExtensionOrder = order
    }
}
