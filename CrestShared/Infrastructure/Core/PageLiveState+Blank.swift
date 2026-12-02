import Foundation

extension PageLiveState {
    // MARK: - Static Variables

    static let blank = PageLiveState(
        url: nil,
        pendingURL: nil,
        title: "",
        isLoading: false,
        canGoBack: false,
        canGoForward: false,
        security: .none,
        failure: nil,
        media: [],
        tabSharing: TabSharingPageFacts(sessions: [], sharedByPageIDs: []),
        address: nil)
}
