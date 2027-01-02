import Foundation

extension DownloadUpdated: FollowedChange {
    @MainActor func apply(to state: CoreState) {
        // The ledger supplies the position. During catch-up or a removal,
        // the read model can still have the row in another slot.
        let index =
            state.downloadRowsStorage.indices.contains(position)
                && state.downloadRowsStorage[position].download.id == row.download.id
            ? position : state.downloadRowsStorage.firstIndex { $0.download.id == row.download.id }
        if let index {
            guard state.downloadRowsStorage[index] != row else { return }
            state.downloadRowsStorage[index] = row
        } else {
            state.downloadPositions = nil
            state.downloadRowsStorage.insert(row, at: min(max(position, 0), state.downloadRowsStorage.count))
        }
        state.downloadBadges.removeValue(forKey: row.download.profileID)?.value = nil
        let revises = refreshesLibrary || index == nil
        if revises { state.downloadListRevisionsStorage[row.download.profileID, default: 0] &+= 1 }
        state.withMutation(keyPath: \.downloadRows) {}
        if revises { state.withMutation(keyPath: \.downloadListRevisions) {} }
    }
}
