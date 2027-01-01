import Foundation

extension DownloadsRemoved {
    @MainActor func apply(to state: CoreState) {
        let removed = Set(downloadIDs)
        state.downloadRowsStorage.removeAll { removed.contains($0.download.id) }
        state.downloadPositions = nil
        for profile in profileIDs {
            state.downloadListRevisionsStorage[profile, default: 0] &+= 1
            state.downloadBadges.removeValue(forKey: profile)?.value = nil
        }
        state.withMutation(keyPath: \.downloadRows) {}
        state.withMutation(keyPath: \.downloadListRevisions) {}
    }
}
