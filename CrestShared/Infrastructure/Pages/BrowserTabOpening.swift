import Foundation

/// A view ready to start once its window has finished presenting the cards.
/// A page the core brings back already heads to what its tab kept, so it
/// needs no first load.
@MainActor
struct BrowserTabOpening {
    // MARK: - Variables

    let page: BrowserPlatformPage
    let tabID: UUID

    // MARK: - Actions - Navigation

    func start() {
        guard !page.isAwaitingPopupNavigation, page.pageEngine.currentURL == nil,
            page.navigationReporter?.pendingURL == nil, page.live.pendingURL == nil
        else { return }
        page.corePage.start(for: tabID)
    }
}
