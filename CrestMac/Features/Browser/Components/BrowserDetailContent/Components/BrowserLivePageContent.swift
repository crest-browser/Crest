import SwiftUI

struct BrowserLivePageContent: View {
    let page: BrowserPage?
    let browser: BrowserStore
    let pages: BrowserPagePool
    /// Which Spaces are locked, for what the page may show of other tabs.
    var spaceAccess: BrowserSpaceAccessController? = nil

    var body: some View {
        if let page {
            BrowserWebContentView(
                page: page,
                browser: browser,
                pages: pages,
                spaceAccess: spaceAccess
            )
        } else {
            BrowserUnloadedPageSurface()
        }
    }
}
