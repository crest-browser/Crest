import SwiftUI

/// One of the Space's own pieces as the layout editor shows it down a side:
/// the sidebar's own pinned tabs, or its title over its tabs, saved and
/// open, drawn as they are so each reads as itself, and taking no input.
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
            if piece.kind == .openTabs {
                // The tabs take what the side has left, the Space's title as
                // far below the pinned tabs as the sidebar keeps it.
                page(space)
                    .frame(minHeight: 120)
                    .padding(.top, BrowserSidebarMetrics.pinnedTabsBottomGap - BrowserLayoutPlan.blockGap)
                    // The page keeps its own inset from the side's edges,
                    // where the piece stands in from them.
                    .padding(.horizontal, -BrowserLayoutPlan.sideInset)
            } else {
                // The pinned tabs at their own height, in a piece as tall as
                // their grid.
                page(space)
                    .fixedSize(horizontal: false, vertical: true)
                    // The section keeps its room above and below the tiles
                    // itself, which the side's gaps stand for here, so the
                    // grid fills the piece rather than centring in it.
                    .padding(.top, -BrowserSidebarMetrics.topSectionGap)
                    .padding(.bottom, -BrowserSidebarMetrics.pinnedTabsBottomGap)
                    .padding(.horizontal, -BrowserLayoutPlan.sideInset)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        }
    }

    private func page(_ space: SpaceModel) -> some View {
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
        .allowsHitTesting(false)
    }
}
