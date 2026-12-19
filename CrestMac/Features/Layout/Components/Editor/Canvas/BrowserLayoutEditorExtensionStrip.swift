import SwiftUI

/// The pinned extensions' strip as the layout editor draws it above the
/// Space's pieces, where the layout places no piece of theirs: the shown
/// Space's own pins as the window shows them, or a place for them where it
/// pins none. It stands for the strip and answers no pointer.
struct BrowserLayoutEditorExtensionStrip: View {
    // MARK: - Variables

    /// What the strip draws from, outside the editor's own editing.
    let context: BrowserLayoutPieceContext
    /// The environment SwiftUI gave the canvas.
    let environment: EnvironmentValues

    // MARK: - Actions - Presentation

    var body: some View {
        Group {
            if let space = context.model.browser.shownSpace, context.shownExtensionPins > 0 {
                BrowserEngineSidebarAccessory(
                    space: space, browser: context.model.browser, pages: context.model.pages, mayAct: { false })
            } else {
                place
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .allowsHitTesting(false)
        .modifier(
            SpaceForegroundBlend(
                spaces: context.sidebar.availableSpaces, selectedSpaceID: context.model.browser.selectedSpaceID)
        )
        .modifier(
            SpacePagerColorScheme(spaces: context.sidebar.availableSpaces, shown: context.model.browser.shownSpace)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(LayoutPieceKind.pinnedExtensions.title))
        .environment(\.self, environment)
    }

    /// Where the Space's pins would stand: a place where the strip's band
    /// stands, with the room the strip keeps round it, the pins' symbol and
    /// name in it.
    private var place: some View {
        let pinsTabs = context.model.browser.shownSpace.map { !$0.pinSource.sidebar.section(.pinned).isEmpty } ?? true
        return BrowserPinnedTabPlace(cornerRadius: BrowserSidebarMetrics.layerCornerRadius())
            .overlay { BrowserLayoutPiecePlaceholder(kind: .pinnedExtensions, form: .column) }
            .padding(.top, BrowserSidebarMetrics.topSectionGap)
            .padding(.bottom, pinsTabs ? 0 : BrowserSidebarMetrics.topSectionGap)
            .padding(.horizontal, BrowserSidebarMetrics.layerInset)
    }
}
