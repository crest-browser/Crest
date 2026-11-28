import SwiftUI

/// Asks, over whatever the window shows, which source a page of the window
/// shares when its own tab is not on screen, as when a call asks from its
/// floating window: over the window's page, or over its content area when it
/// shows no web page. The question names the site that asks.
struct BrowserOffScreenShareRequest: View {
    // MARK: - Variables

    let pages: BrowserPagePool

    var body: some View {
        if let page = pages.offScreenShareRequest, let offer = page.shareSourceOffer {
            BrowserShareSourcePicker(
                offer: offer.keeping { pages.offersToShare($0, from: page) },
                requestingPageID: page.corePage.id,
                tabPlacement: pages.shareTabPlacement(ofPage:),
                requestingTabName: "",
                isOverRequestingTab: false
            ) { choice in
                page.answer(offer, with: choice)
            }
            .id(offer.id)
        }
    }
}
