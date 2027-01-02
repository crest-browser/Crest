import Foundation

extension UploadsOffered {
    /// An answer for the sync engine that asked; the read model holds none of it.
    @MainActor func apply(to state: CoreState) {}

    func note(in receipts: inout CloudTransportReceipts) {
        receipts.offered = uploads
    }
}
