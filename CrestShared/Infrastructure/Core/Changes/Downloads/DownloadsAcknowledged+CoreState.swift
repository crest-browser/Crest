import Foundation

extension DownloadsAcknowledged {
    @MainActor func apply(to state: CoreState) {
        state.downloadBadges.removeValue(forKey: profileID)?.value = nil
    }
}
