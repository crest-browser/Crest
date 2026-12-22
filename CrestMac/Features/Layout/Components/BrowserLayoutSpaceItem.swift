import SwiftUI

/// Something a layout places among the Space's own pieces, in the Space's
/// page: itself on the page the window shows, and a still picture of itself
/// on a page beside it, which a swipe brings in.
struct BrowserLayoutSpaceItem: View {
    // MARK: - Variables

    let item: LayoutItem
    let parts: BrowserLayoutSpaceParts
    let isShown: Bool

    // MARK: - Actions - Presentation

    var body: some View {
        if let side = parts.side {
            BrowserLayoutSideItem(
                item: item, side: side, isTitleRow: false, context: isShown ? parts.context : parts.context.lifted
            )
            .allowsHitTesting(isShown && !parts.isPicture)
        }
    }
}
