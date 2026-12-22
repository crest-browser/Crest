import Foundation

extension ElementsUnblocked {
    /// Blocked elements that show again change no model:
    /// `CrestCore.unblockElements` hears it.
    @MainActor func apply(to state: CoreState) {}

    @MainActor func apply(to core: CrestCore, in batch: inout CoreChangeBatch) {
        batch.elementsUnblocked.append(self)
    }
}
