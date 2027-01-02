import SwiftUI

struct BrowserQuickWindowPageContent: View {
    let model: BrowserQuickWindowModel

    @Environment(\.accessibilityReduceTransparency)
    private var reduceTransparency

    var body: some View {
        Group {
            if let page = model.page, let pages = model.pages {
                BrowserWebContentView(
                    page: page,
                    browser: model.browser,
                    pages: pages,
                    isInSinglePageWindow: true
                )
                .environment(\.spaceChromeAccent, model.spaceModel?.settings.paint.primary.color)
            } else if model.window.lease?.wasReleasedForMemoryPressure == true {
                BrowserQuickWindowReleasedPageView(
                    reduceTransparency: reduceTransparency,
                    restore: model.window.restorePage
                )
            } else {
                BrowserQuickWindowLookupStartView(space: model.spaceModel?.identity)
            }
        }
    }
}
