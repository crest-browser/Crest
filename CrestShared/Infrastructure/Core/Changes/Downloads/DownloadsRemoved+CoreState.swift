import Foundation

extension DownloadsRemoved {
    @MainActor func apply(to state: CoreState) {
        let removed = Set(downloadIDs)
        var profiles: Set<UUID> = []
        state.downloadRowsStorage.removeAll { row in
            guard removed.contains(row.download.id) else { return false }
            profiles.insert(row.download.profileID)
            return true
        }
        guard !profiles.isEmpty else { return }
        state.downloadPositions = nil
        for profile in profiles { state.downloadListRevisionsStorage[profile, default: 0] &+= 1 }
        state.withMutation(keyPath: \.downloadRows) {}
        state.withMutation(keyPath: \.downloadListRevisions) {}
    }
}
