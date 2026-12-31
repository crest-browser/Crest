import Foundation

/// A view ready to start once its window has finished presenting the cards.
/// A cold tab gets one chance to restore the engine state that accompanied
/// the history the core opened with.
@MainActor
struct BrowserTabOpening {
    // MARK: - Variables

    let page: BrowserPlatformPage
    let tabID: UUID
    let state: Data?
    let url: URL?

    // MARK: - Actions - Navigation

    func start() {
        guard !page.isAwaitingPopupNavigation, page.pageEngine.currentURL == nil,
            page.navigationReporter?.pendingURL == nil, page.live.pendingURL == nil
        else { return }
        if let state, let url, page.restoreInteractionState(state, expecting: url) { return }
        page.corePage.start(for: tabID)
    }
}
