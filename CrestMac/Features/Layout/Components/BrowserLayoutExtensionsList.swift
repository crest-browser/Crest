import SwiftUI

/// The Extensions button's list: the button's own plate grown into every
/// extension the shown Space has, drawn over the region that holds the
/// button, as the Space Selector's plate grows into its list.
///
/// The core places the plate (``LayoutExtensionsListPlacement``): in a side
/// its header is the button's own row, the button lit where it stands, and
/// it grows toward the free room; down a rail it opens beside the rail,
/// level with the button; under a bar, and held in the address field, it
/// drops from the button, and the button stays lit. The rows come in after
/// the plate, nearest the button first, and fade before it folds back.
struct BrowserLayoutExtensionsList: View {
    // MARK: - Static Variables

    private static let titleInset: CGFloat = 14

    // MARK: - Variables

    let context: BrowserLayoutPieceContext
    let presentation: BrowserLayoutPlatePresentation
    /// The button's frame and form, in the space the list is laid out in.
    let control: CGRect
    let form: BrowserLayoutPieceForm
    /// The size of the space the list is laid out in, and whether it stands
    /// against the window's leading edge, so a rail's list opens away from it.
    let space: CGSize
    /// Where that space stands in the window.
    let region: CGRect
    let standsAtLeadingEdge: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isGrown = false
    @State private var showsRows = false

    private var browser: BrowserStore { context.model.browser }

    // MARK: - Actions - Drawing

    var body: some View {
        if let shown = browser.shownSpace {
            let page = context.page(shownIn: shown)
            let contentHeight = BrowserEngineExtensionsList.height(of: shown, page: page, browser: browser)
            let list = placement(contentHeight: contentHeight)
            let open = list.frame.rect
            let frame = isGrown || reduceMotion ? open : control
            ZStack(alignment: .topLeading) {
                plate(shown, page: page, contentHeight: contentHeight, list: list)
                    // The rows keep their places as the plate uncovers them.
                    .offset(
                        x: open.minX - frame.minX,
                        y: list.growsUp ? open.maxY - frame.maxY : open.minY - frame.minY
                    )
                    .frame(
                        width: frame.width, height: frame.height,
                        alignment: list.growsUp ? .bottomLeading : .topLeading
                    )
                    .clipShape(BrowserLayoutSpaceSelector.fieldShape)
                    .modifier(BrowserLayoutPlateSurface(isGrown: isGrown))
                    .opacity(reduceMotion && !isGrown ? 0 : 1)
                    .position(x: frame.midX, y: frame.midY)
            }
            .frame(width: space.width, height: space.height, alignment: .topLeading)
            .animation(plateAnimation, value: isGrown)
            .onChange(of: open, initial: true) { _, open in
                presentation.plateFrame = open.offsetBy(dx: region.minX, dy: region.minY)
            }
            .onAppear {
                isGrown = presentation.phase.isGrown
                showsRows = presentation.phase.showsRows
            }
            .onChange(of: presentation.phase) { _, phase in
                isGrown = phase.isGrown
                showsRows = phase.showsRows
            }
            .onChange(of: browser.selectedSpaceID) { _, _ in
                // Another Space's extensions are its own, so showing it
                // closes the list.
                if presentation.isOpen { presentation.close() }
            }
        }
    }

    private var plateAnimation: Animation {
        reduceMotion ? CrestMotion.reducedMotionFade : CrestMotion.plateMorph
    }

    /// The header, the hairline and the rows, laid out at the list's full
    /// size, so the plate uncovers them as it grows.
    private func plate(
        _ shown: SpaceModel, page: BrowserPage?, contentHeight: CGFloat, list: LayoutExtensionsListPlacement
    ) -> some View {
        VStack(spacing: 0) {
            if list.drops {
                rows(shown, page: page, contentHeight: contentHeight, list: list)
            } else if list.growsUp {
                rows(shown, page: page, contentHeight: contentHeight, list: list)
                hairline(list)
                header(list)
            } else {
                header(list)
                hairline(list)
                rows(shown, page: page, contentHeight: contentHeight, list: list)
            }
        }
        .frame(width: list.frame.width, height: list.frame.height)
    }

    /// The line between the header and the rows.
    private func hairline(_ list: LayoutExtensionsListPlacement) -> some View {
        Divider().frame(height: list.hairline)
    }

    /// The button's row: the list's title, and the button lit where it
    /// stands, which closes the list.
    private func header(_ list: LayoutExtensionsListPlacement) -> some View {
        let open = list.frame.rect
        return Button(action: presentation.close) {
            ZStack(alignment: .leading) {
                Text(LayoutPieceKind.extensions.title)
                    .font(CrestTypography.label.weight(.semibold))
                    .padding(.leading, Self.titleInset)
                if !form.isRail {
                    // Over the button itself, which the plate covers.
                    Image(systemName: LayoutPieceKind.extensions.symbol)
                        .frame(width: control.width, height: control.height)
                        .background {
                            RoundedRectangle(cornerRadius: CrestRadius.compact, style: .continuous)
                                .fill(CrestColor.selection)
                        }
                        .offset(x: control.minX - open.minX)
                }
            }
            .frame(width: open.width, height: list.headerHeight, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// Every extension, scrolling where they outgrow the room.
    private func rows(
        _ shown: SpaceModel, page: BrowserPage?, contentHeight: CGFloat, list: LayoutExtensionsListPlacement
    ) -> some View {
        ScrollView(.vertical) {
            BrowserEngineExtensionsList(
                space: shown, page: page, browser: browser, control: presentation.controlFrame,
                growsUp: list.growsUp, showsRows: showsRows, close: presentation.close(then:))
        }
        .scrollIndicators(.never)
        .scrollDisabled(list.rowsHeight >= contentHeight)
        .frame(height: list.rowsHeight)
    }

    // MARK: - Actions - Placing

    /// Where the core places the list once grown out of the button, its rows
    /// `contentHeight` tall in all, or the button alone where it can't say.
    private func placement(contentHeight: CGFloat) -> LayoutExtensionsListPlacement {
        let facts = LayoutButtonListFacts(
            control: LayoutFrame(control), form: form.layoutForm, inBar: form.isAcross && !form.isInSide,
            width: space.width, height: space.height, opensTrailing: standsAtLeadingEdge)
        return (try? browser.core.query(OpenExtensionsList(facts: facts, contentHeight: contentHeight)))
            ?? LayoutExtensionsListPlacement(
                frame: LayoutFrame(control), growsUp: false, drops: true, headerHeight: 0, hairline: 0, rowsHeight: 0)
    }
}
