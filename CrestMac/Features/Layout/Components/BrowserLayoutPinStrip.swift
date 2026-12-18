import SwiftUI

/// The shown Space's pinned tabs in a line: a row across a bar or a side, or
/// a column down a rail. They are the sidebar's own tiles, a cell each, with
/// its hover, menus and previews, and the selection glides between them as
/// it does there. A wide side shows the sidebar's own grid of them.
struct BrowserLayoutPinStrip: View {
    // MARK: - Static Variables

    /// The most pins a rail shows at once.
    private static let railShows = 6

    // MARK: - Variables

    let model: BrowserRootModel
    let form: BrowserLayoutPieceForm

    @Environment(\.browserLayoutGrid) private var grid
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Leads the tiles' selection, so each draws none of its own and the
    /// strip draws it as one surface that moves between them.
    @State private var stage = BrowserSidebarSelectionStage()

    /// The line the tiles stand in: a cell each, as the line's buttons are.
    private var run: BrowserPinnedTabArrangement.Run {
        let unit = BrowserLayoutPlan.unit
        guard form.isAcross else {
            return .init(
                isAcross: false, tile: CGSize(width: unit, height: unit),
                spacing: BrowserLayoutPlan.span(2) - 2 * unit, cornerRadius: BrowserLayoutPlan.plateRadius)
        }
        return .init(
            isAcross: true, tile: CGSize(width: grid.column, height: unit), spacing: grid.gap,
            cornerRadius: BrowserLayoutPlan.plateRadius)
    }

    // MARK: - Actions - Presentation

    var body: some View {
        if let space = model.browser.shownSpace, let window = model.browser.windowModel {
            let context = listContext(space: space, window: window)
            if form.isAcross {
                ScrollView(.horizontal, showsIndicators: false) {
                    tiles(context)
                        .frame(maxHeight: .infinity)
                }
            } else {
                // A rail shows a few pins and scrolls through the rest, and
                // in a short window gives way down to one, so the pieces
                // below stay on show.
                let shows = min(space.shownPins.count, Self.railShows)
                ScrollView(.vertical, showsIndicators: false) {
                    tiles(context)
                        .frame(maxWidth: .infinity)
                }
                .frame(minHeight: shows > 0 ? run.tile.height : 0, maxHeight: run.length(of: shows))
            }
        }
    }

    private func tiles(_ context: BrowserSidebarListContext) -> some View {
        let shownID = context.window.shownTabID(in: context.space.id)
        let run = self.run
        return BrowserPinnedTabsDropSection(context: context)
            .environment(\.browserPinnedTabArrangement, BrowserPinnedTabArrangement(run: run))
            .environment(\.browserSidebarSelectionStage, stage)
            .environment(model.sidebarInteraction)
            // The tiles hand their backgrounds here, under their icons, as
            // the sidebar's hand them to the Space.
            .backgroundPreferenceValue(BrowserSidebarTileUnderlay.self) { tiles in
                BrowserLayoutPinSurfaces(
                    tiles: tiles, selectedID: shownID, cornerRadius: run.cornerRadius,
                    glide: CrestMotion.selectionGlide.unlessReducingMotion(reduceMotion))
            }
            .onAppear { stage.leadTiles(shownElsewhere: []) }
    }

    /// The Space and this window as the read model keeps them, and what the
    /// tiles act through, as the sidebar's.
    private func listContext(space: SpaceModel, window: WindowStateModel) -> BrowserSidebarListContext {
        let browser = model.browser
        let assignment = BrowserSpaceRuntimeAssignment(space: space)
        return BrowserSidebarListContext(
            space: space, window: window, favicons: browser.core.state.favicons, browser: browser,
            spaceAccess: model.spaceAccess,
            pageAccess: BrowserSidebarPageAccess(pages: model.pages, browser: browser, spaceAccess: model.spaceAccess),
            tabActions: BrowserSidebarTabActions(
                assignment: assignment, browser: browser,
                reorderState: model.sidebarInteraction.sidebarReorderState, pages: model.pages,
                spaceAccess: model.spaceAccess),
            capabilities: BrowserInteractionCapabilities(),
            select: { [model] tabID in
                browser.tabMultiSelection.click(tabID, units: BrowserSidebarSelection.itemUnits(in: browser))
                browser.selectTab(tabID)
                model.pages.select()
            },
            restoreSavedLocation: { [model] tabID in
                BrowserSavedLocationRestoreAction(
                    browser: browser, pages: model.pages, spaceAccess: model.spaceAccess,
                    show: { assignment in
                        browser.selectTab(assignment.tabID)
                        model.pages.select()
                        return model.pages.activePage(matching: assignment)
                    }
                ).perform(BrowserTabRuntimeAssignment(tabID: tabID, spaceID: space.id, profileID: space.profileID))
            })
    }
}

/// The backgrounds of a line of pinned tiles, under their icons: each tile's
/// own, and the selection as one surface that moves from tile to tile.
private struct BrowserLayoutPinSurfaces: View {
    // MARK: - Variables

    let tiles: [BrowserSidebarTileUnderlay.Tile]
    /// The tab the window shows, whose tile the selection lies on.
    let selectedID: UUID?
    let cornerRadius: CGFloat
    let glide: Animation?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: - Actions - Presentation

    var body: some View {
        let appearance = BrowserDeviceAppearanceStore.shared.tabs
        GeometryReader { proxy in
            ForEach(tiles) { tile in
                surface(of: tile, in: proxy, isSelected: false, appearance: appearance)
            }
            if let selected = tiles.first(where: { $0.id == selectedID }) {
                surface(of: selected, in: proxy, isSelected: true, appearance: appearance)
                    .animation(glide, value: selectedID)
                    .transition(.opacity)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func surface(
        of tile: BrowserSidebarTileUnderlay.Tile, in proxy: GeometryProxy, isSelected: Bool,
        appearance: BrowserTabAppearance
    ) -> some View {
        let rect = proxy[tile.bounds]
        return Color.clear
            .frame(width: rect.width, height: rect.height)
            .modifier(
                BrowserTabAppearanceSurface(
                    appearance: appearance, accent: tile.accent, isPinned: true, isSelected: isSelected,
                    isHovering: !isSelected && tile.hovering, selectionEmphasis: !isSelected && tile.emphasized,
                    cornerRadius: cornerRadius)
            )
            .modifier(SurfaceToneAppearance())
            .animation(CrestMotion.palette.unlessReducingMotion(reduceMotion), value: tile.accent)
            .position(x: rect.midX, y: rect.midY)
    }
}
