import SwiftUI

/// The pinned extensions as the layout editor draws them where the layout
/// places no piece of theirs: their strip above the Space's pieces, the
/// shown Space's own pins as the window shows them or a place for them
/// where it pins none, or, where no wide side holds the strip, their cells
/// ending a bar's row, as a piece of theirs would stand there. It stands
/// for them and answers no pointer.
struct BrowserLayoutEditorExtensionStrip: View {
    // MARK: - Variables

    /// What the strip draws from, outside the editor's own editing.
    let context: BrowserLayoutPieceContext
    /// The columns of the bar's row the pins end, nil where they head a
    /// side.
    let line: BrowserLayoutGrid?
    /// The environment SwiftUI gave the canvas.
    let environment: EnvironmentValues

    // MARK: - Actions - Presentation

    var body: some View {
        Group {
            if let line {
                BrowserLayoutPieceView(piece: BrowserLayoutPlan.standInExtensions, form: .bar, context: context)
                    .environment(\.browserLayoutGrid, line)
                    .environment(\.browserLayoutIsPicture, true)
            } else if let space = context.model.browser.shownSpace, context.shownExtensionPins > 0 {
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
