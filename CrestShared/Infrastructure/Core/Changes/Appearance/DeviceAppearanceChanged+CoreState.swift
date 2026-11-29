import Foundation

extension DeviceAppearanceChanged {
    /// The Mac keeps its appearance in its own store until it adopts the core's.
    @MainActor func apply(to state: CoreState) {}
}
