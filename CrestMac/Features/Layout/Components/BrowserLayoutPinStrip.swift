import SwiftUI

/// The shown Space's pinned tabs in a line: a row across a bar or a side, or
/// a column down a rail. They are the sidebar's own tiles, a cell each, with
/// its hover, menus and previews, and the selection glides between them as
/// it does there. A wide side shows the sidebar's own grid of them.
///
/// While a Space swipe moves, each Space in view has a page of its own pins
/// that slides with it, or fades where motion is reduced, as the sidebar's
/// pages do; only the shown Space's takes input. The piece's ends soften
/// as the pages slide through them.
struct BrowserLayoutPinStrip: View {
    // MARK: - Static Variables

    /// The most pins a rail shows at once: as many as its piece may hold.
    static let railShows = TabPlacement.pinnedCapacity

    // MARK: - Variables

    let model: BrowserRootModel
    let form: BrowserLayoutPieceForm
    /// How many cells the piece holds, in all its rows.
    let holds: Int
    /// Whether the piece stands at its whole size, with a place for each pin
    /// it has room for, as the layout editor draws it.
    let showsPlaces: Bool
    /// How many rows the line stands in: both of a bar's where it takes
    /// them.
    var lines = 1

    @Environment(\.browserLayoutGrid) private var grid
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Leads the tiles' selection where no list moves it, so each draws
    /// none of its own and the strip draws it as one surface that moves
    /// between them.
    @State private var ownStage = BrowserSidebarSelectionStage()
    /// What the editor's picture of the tiles registers, apart from the
    /// window's sidebar, so they never stand in for the window's tiles.
    @State private var pictureInteraction = BrowserSidebarInteractionState.detached()

    /// The drag and the tiles' places the strip shares with the window's
    /// sidebar, or, in the editor's picture, its own.
    private var interaction: BrowserSidebarInteractionState {
        showsPlaces ? pictureInteraction : model.sidebarInteraction
    }

    // MARK: - Actions - Arrangement

    /// How the pins stand in a line in `form`: a cell each, as the line's
    /// buttons are, `holds` of them over `lines` rows, at their whole size
    /// while `showsPlaces`.
    static func arrangement(
        form: BrowserLayoutPieceForm, grid: BrowserLayoutGrid, holds: Int, showsPlaces: Bool, lines: Int = 1
    ) -> BrowserPinnedTabArrangement {
        let unit = BrowserLayoutPlan.unit
        let run: BrowserPinnedTabArrangement.Run =
            form.isAcross
            ? .init(
                isAcross: true, tile: CGSize(width: grid.column, height: unit), spacing: grid.gap,
                cornerRadius: BrowserLayoutPlan.plateRadius, lines: max(1, lines),
                lineSpacing: BrowserLayoutPlan.barLineSpacing)
            : .init(
                isAcross: false, tile: CGSize(width: unit, height: unit),
                spacing: BrowserLayoutPlan.span(2) - 2 * unit, cornerRadius: BrowserLayoutPlan.plateRadius)
        return BrowserPinnedTabArrangement(run: run, holds: holds, showsPlaces: showsPlaces)
    }

    private var arrangement: BrowserPinnedTabArrangement {
        Self.arrangement(form: form, grid: grid, holds: holds, showsPlaces: showsPlaces, lines: lines)
    }

    /// How many cells a Space's pins take in `form`: one for each pin, as
    /// many as the piece holds while it shows its places or the Space is
    /// locked, the drop zone's while a tab is carried to a Space with none,
    /// and one more while a tab is aimed into them. A rail shows a few at
    /// once.
    static func cells(
        pins: Int, form: BrowserLayoutPieceForm, grid: BrowserLayoutGrid, holds: Int, showsPlaces: Bool,
        isLocked: Bool, carryingTab: Bool, aimingTab: Bool, lines: Int = 1
    ) -> Int {
        let cells = arrangement(form: form, grid: grid, holds: holds, showsPlaces: showsPlaces, lines: lines)
            .cells(for: isLocked ? holds : pins, carryingTab: carryingTab, aimingTab: aimingTab)
        return form.isRail ? min(cells, railShows) : cells
    }

    /// How far `cells` cells reach along a line in `form`, standing in
    /// `lines` rows of a piece that holds `holds`.
    static func reach(
        ofCells cells: Int, form: BrowserLayoutPieceForm, grid: BrowserLayoutGrid, lines: Int = 1, holds: Int = 0
    ) -> CGFloat {
        guard cells > 0 else { return 0 }
        if form.isRail { return BrowserLayoutPlan.span(cells) }
        let columns = lines > 1 ? min(cells, (max(cells, holds) + lines - 1) / lines) : cells
        return grid.span(columns)
    }

    /// How far `space`'s pins reach along the line.
    private func reach(of space: SpaceModel) -> CGFloat {
        let cells = Self.cells(
            pins: space.shownPins.count, form: form, grid: grid, holds: holds, showsPlaces: showsPlaces,
            isLocked: model.spaceAccess.isLocked(space),
            carryingTab: interaction.carriesTab(into: space), aimingTab: interaction.aimsTab(into: space),
            lines: lines)
        return Self.reach(ofCells: cells, form: form, grid: grid, lines: lines, holds: holds)
    }

    // MARK: - Actions - Presentation

    var body: some View {
        let shownID = model.browser.shownSpace?.id
        // Outside the editor, each Space a swipe has in view, in the order
        // they stand; the editor shows the shown Space's alone.
        let spaceIDs =
            showsPlaces ? shownID.map { [$0] } ?? [] : model.layoutSwipe.spaceIDs(shownID: shownID)
        // While a swipe moves, each page stands at its own length from the
        // piece's leading edge, however far the piece has eased.
        let pages = !showsPlaces && form.isAcross && model.layoutSwipe.sample != nil
        let slides = !showsPlaces && !reduceMotion && model.layoutSwipe.sample != nil
        ZStack(alignment: .topLeading) {
            ForEach(spaceIDs, id: \.self) { spaceID in
                if let space = model.browser.spaceModel(spaceID) {
                    page(space, isShown: spaceID == shownID)
                }
            }
        }
        // A settling slide moves the pages on its own curve, wherever the
        // piece stands.
        .animation(showsPlaces ? nil : model.layoutSwipe.settleAnimation, value: model.layoutSwipe.sample)
        .frame(minWidth: pages ? 0 : nil, maxWidth: pages ? .infinity : nil, alignment: .topLeading)
        .modifier(BrowserLayoutSpacePageEnds(travel: model.layoutSwipe.travel, softens: slides))
    }

    /// `space`'s pins, where a swipe places them: across, each Space's at
    /// its own length, the one a gap after the other, sliding through the
    /// room as it eases from the one's length to the other's; down a rail,
    /// a rail's width apart. Where motion is reduced they fade instead.
    /// At rest the shown Space's fill the room, which a narrow row may
    /// squeeze, and scroll.
    private func page(_ space: SpaceModel, isShown: Bool) -> some View {
        let sample = showsPlaces ? nil : model.layoutSwipe.sample
        let step =
            form.isAcross
            ? (sample.flatMap { model.browser.spaceModel($0.leadingID) }.map(reach(of:)) ?? 0) + grid.gap
            : BrowserLayoutPlan.unit
        return pins(of: space, isShown: isShown)
            // Each page wears its own Space's ink, as the sidebar's pages do,
            // so the one a swipe leaves keeps it as it goes.
            .modifier(SpaceColorScheme(branding: space.settings.look))
            .frame(width: sample != nil && form.isAcross ? reach(of: space) : nil, alignment: .leading)
            .modifier(BrowserLayoutSpacePage(sample: sample, spaceID: space.id, step: step))
            .allowsHitTesting(isShown)
            .accessibilityHidden(!isShown)
    }

    /// `space`'s pins in their line, or, while the Space is locked, the
    /// room they keep.
    @ViewBuilder private func pins(of space: SpaceModel, isShown: Bool) -> some View {
        if model.spaceAccess.isLocked(space) {
            BrowserLayoutBrowsingStandIn(kind: .pinnedTabs, form: form, isLocked: true)
        } else if let window = model.browser.windowModel {
            let context = listContext(space: space, window: window)
            let selection = takesSelection(context, isShown: isShown) ? model.layoutSelection : nil
            // The piece stands as long as its cells; a narrow row squeezes it
            // and the pins scroll.
            Group {
                if form.isAcross {
                    ScrollView(.horizontal, showsIndicators: false) {
                        tiles(context, selection: selection)
                            .frame(maxHeight: .infinity)
                            .modifier(BrowserLayoutSidewaysWheel())
                            .modifier(BrowserLayoutSelectionRoom())
                    }
                    .modifier(BrowserLayoutPlainScrollEdges())
                } else {
                    ScrollView(.vertical, showsIndicators: false) {
                        tiles(context, selection: selection)
                            .frame(maxWidth: .infinity)
                            .modifier(BrowserLayoutSelectionRoom())
                    }
                    .modifier(BrowserLayoutPlainScrollEdges())
                }
            }
            .environment(\.browserLayoutSelection, selection)
        }
    }

    /// Whether the tiles of the shown Space take the window's selection,
    /// which glides between them and the open tabs' chips: outside the
    /// editor, and where the Space's list doesn't move it.
    private func takesSelection(_ context: BrowserSidebarListContext, isShown: Bool) -> Bool {
        isShown && !showsPlaces && interaction.lentSelectionStage(for: context.space.id)?.leadsTiles != true
    }

    private func tiles(_ context: BrowserSidebarListContext, selection: BrowserLayoutSelection?) -> some View {
        let shownID = context.window.shownTabID(in: context.space.id)
        var arrangement = arrangement
        let pins = context.space.shownPins.count
        // The pins open a place only for a tab aimed into them, never for
        // one carried anywhere else.
        arrangement.opensPlace =
            !showsPlaces && pins > 0 && pins < holds && interaction.aimsTab(into: context.space)
        let cornerRadius = arrangement.run?.cornerRadius ?? BrowserLayoutPlan.plateRadius
        // The selection the Space's list moves between its rows and these
        // tiles, over the window, while it leads them; without the list, the
        // strip moves it.
        let lent = interaction.lentSelectionStage(for: context.space.id)
        let followsList = lent?.leadsTiles == true
        let stage = followsList ? lent ?? ownStage : ownStage
        return BrowserPinnedTabsDropSection(context: context)
            .environment(\.browserPinnedTabArrangement, arrangement)
            .environment(\.browserSidebarSelectionStage, stage)
            .environment(\.browserTabPreviewStandsInBar, !form.isInSide)
            .environment(interaction)
            // The tiles hand their backgrounds here, under their icons, as
            // the sidebar's hand them to the Space, so each Space's page
            // carries its own.
            .backgroundPreferenceValue(BrowserSidebarTileUnderlay.self) { tiles in
                BrowserLayoutPinSurfaces(
                    tiles: tiles, selectedID: shownID, followsList: followsList, cornerRadius: cornerRadius,
                    glide: CrestMotion.selectionGlide.unlessReducingMotion(reduceMotion)
                )
                .environment(\.browserLayoutSelection, selection)
            }
            .onAppear { ownStage.leadTiles(shownElsewhere: []) }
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
                reorderState: interaction.sidebarReorderState, pages: model.pages,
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
/// own, and the selection as one surface that moves from tile to tile, or
/// where the Space's list or the window's layout selection moves it, as the
/// tile it lands on draws it.
private struct BrowserLayoutPinSurfaces: View {
    // MARK: - Variables

    let tiles: [BrowserSidebarTileUnderlay.Tile]
    /// The tab the window shows, whose tile the selection lies on.
    let selectedID: UUID?
    /// Whether the Space's list moves the selection to and from the tiles,
    /// over the window, so each draws what the list hands it.
    let followsList: Bool
    let cornerRadius: CGFloat
    let glide: Animation?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The window's selection, which glides between these tiles and the
    /// open tabs' chips, if the tiles take it.
    @Environment(\.browserLayoutSelection) private var selection

    // MARK: - Actions - Presentation

    var body: some View {
        let appearance = BrowserDeviceAppearanceStore.shared.tabs
        GeometryReader { proxy in
            ForEach(tiles) { tile in
                surface(of: tile, in: proxy, isSelected: followsList && tile.selected, appearance: appearance)
            }
            if followsList {
                // The list draws the selection's way to the tiles.
            } else if let selection, selection.glide.pose != nil {
                // On its way, over the tiles' own surfaces.
                BrowserSidebarSelectionGlideSlice(glide: selection.glide)
            } else if let selected = tiles.first(where: { $0.id == selectedID }) {
                surface(of: selected, in: proxy, isSelected: true, appearance: appearance, places: false)
                    .animation(selection == nil ? glide : nil, value: selectedID)
                    .transition(.opacity)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The surface of `tile`, which tells the window's selection where the
    /// tile lies where it `places` it.
    private func surface(
        of tile: BrowserSidebarTileUnderlay.Tile, in proxy: GeometryProxy, isSelected: Bool,
        appearance: BrowserTabAppearance, places: Bool = true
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
            .modifier(
                BrowserLayoutSelectionPlace(
                    tabIDs: places ? [tile.id] : [], cornerRadius: cornerRadius, accent: tile.accent, isPinned: true)
            )
            .position(x: rect.midX, y: rect.midY)
    }
}
