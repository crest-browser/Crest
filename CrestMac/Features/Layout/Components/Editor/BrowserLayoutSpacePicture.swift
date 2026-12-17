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
    /// How tall the picture draws at its own height, which a piece of fixed
    /// height scales it into.
    @State private var naturalHeight: CGFloat = 0

    // MARK: - Actions - Presentation

    var body: some View {
        if let space = context.model.browser.shownSpace {
            if piece.kind == .openTabs {
                // The tabs take what the side has left.
                page(space)
                    .frame(minHeight: 120)
            } else {
                // The pinned tabs keep their own height, scaled down whole
                // where the piece is shorter, so none is cut off, and
                // centred where it is taller.
                GeometryReader { proxy in
                    let scale = naturalHeight > proxy.size.height ? proxy.size.height / naturalHeight : 1
                    page(space)
                        .fixedSize(horizontal: false, vertical: true)
                        .onGeometryChange(for: CGFloat.self) {
                            $0.size.height
                        } action: {
                            naturalHeight = $0
                        }
                        .scaleEffect(scale, anchor: .top)
                        .frame(
                            width: proxy.size.width, height: proxy.size.height, alignment: scale < 1 ? .top : .center)
                }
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
