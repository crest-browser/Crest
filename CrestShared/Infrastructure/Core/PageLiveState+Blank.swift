import Foundation

// The core's `PageLiveState.Blank` is internal because the contract generator
// cannot spell a static that holds `TabSharingPageFacts`, so Swift keeps this one.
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
