import Foundation

extension DeviceLayoutChanged {
    @MainActor func apply(to state: CoreState) {
        state.deviceLayout = layout
    }

    @MainActor func apply(to core: CrestCore, in batch: inout CoreChangeBatch) {
        apply(to: core.state)
    }
}
