import SwiftUI

/// One of the Space's own pieces as the layout editor shows it down a side:
/// the sidebar's own pinned tabs, title or tabs, saved and open, drawn as
/// they are so each reads as itself, and taking no input.
struct BrowserLayoutSpacePicture: View {
    // MARK: - Variables

    let piece: LayoutPiece
    let context: BrowserLayoutPieceContext

    @Namespace private var tabPromotion
    /// A tab preview no window hosts, so resting on a tab in the picture
    /// shows no card.
    @State private var quietPreview = BrowserTabPreviewState()

    // MARK: - Actions - Presentation

    var body: some View {
        if let space = context.model.browser.shownSpace {
            BrowserSidebarSpacePage(
                space: space,
                isSelected: true,
                context: context.sidebar,
                pages: context.model.pages,
                openNewTab: {},
                commandSurfaceNamespace: context.commandSurfaceNamespace,
                tabPromotionNamespace: tabPromotion
            )
            .environment(\.browserLayoutSpaceParts, BrowserLayoutSpaceParts(picturing: piece, context: context))
            .environment(\.browserTabPreviewState, quietPreview)
            // The pinned tabs and the title take the height they need; the
            // tabs take what the side has left.
            .fixedSize(horizontal: false, vertical: piece.kind != .openTabs)
            .frame(minHeight: piece.kind == .openTabs ? 120 : nil)
            .allowsHitTesting(false)
            // The tab list is an AppKit view, which SwiftUI's hit testing
            // leaves taking clicks; a cover over it takes them for the
            // piece instead.
            .overlay { Color.clear.contentShape(Rectangle()) }
        }
    }
}
