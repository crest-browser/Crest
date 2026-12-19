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
    /// How many cells the piece holds.
    let holds: Int
    /// Whether the piece stands at its whole size, with a place for each pin
    /// it has room for, as the layout editor draws it.
    let showsPlaces: Bool

    @Environment(\.browserLayoutGrid) private var grid
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection
    /// Leads the tiles' selection, so each draws none of its own and the
    /// strip draws it as one surface that moves between them.
    @State private var stage = BrowserSidebarSelectionStage()

    // MARK: - Actions - Arrangement

    /// How the pins stand in a line in `form`: a cell each, as the line's
    /// buttons are, `holds` of them, at their whole size while
    /// `showsPlaces`.
    static func arrangement(
        form: BrowserLayoutPieceForm, grid: BrowserLayoutGrid, holds: Int, showsPlaces: Bool
    ) -> BrowserPinnedTabArrangement {
        let unit = BrowserLayoutPlan.unit
        let run: BrowserPinnedTabArrangement.Run =
            form.isAcross
            ? .init(
                isAcross: true, tile: CGSize(width: grid.column, height: unit), spacing: grid.gap,
                cornerRadius: BrowserLayoutPlan.plateRadius)
            : .init(
                isAcross: false, tile: CGSize(width: unit, height: unit),
                spacing: BrowserLayoutPlan.span(2) - 2 * unit, cornerRadius: BrowserLayoutPlan.plateRadius)
        return BrowserPinnedTabArrangement(run: run, holds: holds, showsPlaces: showsPlaces)
    }

    private var arrangement: BrowserPinnedTabArrangement {
        Self.arrangement(form: form, grid: grid, holds: holds, showsPlaces: showsPlaces)
    }

    /// How many cells a Space's pins take in `form`: one for each pin, as
    /// many as the piece holds while it shows its places or the Space is
    /// locked, and the drop zone's while a tab is carried to a Space with
    /// none. A rail shows a few at once.
    static func cells(
        pins: Int, form: BrowserLayoutPieceForm, grid: BrowserLayoutGrid, holds: Int, showsPlaces: Bool,
        isLocked: Bool, carryingTab: Bool
    ) -> Int {
        let cells = arrangement(form: form, grid: grid, holds: holds, showsPlaces: showsPlaces)
            .cells(for: isLocked ? holds : pins, carryingTab: carryingTab)
        return form.isRail ? min(cells, railShows) : cells
    }

    /// How far `cells` cells reach along a line in `form`.
    static func reach(ofCells cells: Int, form: BrowserLayoutPieceForm, grid: BrowserLayoutGrid) -> CGFloat {
        guard cells > 0 else { return 0 }
        return form.isRail ? BrowserLayoutPlan.span(cells) : grid.span(cells)
    }

    /// How far `space`'s pins reach along the line.
    private func reach(of space: SpaceModel) -> CGFloat {
        let cells = Self.cells(
            pins: space.shownPins.count, form: form, grid: grid, holds: holds, showsPlaces: showsPlaces,
            isLocked: model.spaceAccess.isLocked(space),
            carryingTab: model.sidebarInteraction.carriesTab(into: space))
        return Self.reach(ofCells: cells, form: form, grid: grid)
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
        .frame(minWidth: pages ? 0 : nil, maxWidth: pages ? .infinity : nil, alignment: .topLeading)
        .modifier(BrowserLayoutPinStripEnds(travel: model.layoutSwipe.travel, softens: slides))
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
        let direction: CGFloat = layoutDirection == .leftToRight ? 1 : -1
        let slides = sample != nil && !reduceMotion
        // A page that comes into view as a slide sets off starts a page
        // away on its own side, so it slides in rather than fading in place.
        let side: CGFloat = sample?.leadingID == space.id && sample?.trailingID != space.id ? -1 : 1
        return pins(of: space)
            // Each page wears its own Space's ink, as the sidebar's pages do,
            // so the one a swipe leaves keeps it as it goes.
            .modifier(SpaceColorScheme(branding: space.settings.look))
            .frame(width: sample != nil && form.isAcross ? reach(of: space) : nil, alignment: .leading)
            .offset(x: slides ? (sample?.offset(of: space.id, step: step) ?? 0) * direction : 0)
            .opacity(reduceMotion ? sample?.opacity(of: space.id) ?? 1 : 1)
            .transition(
                .asymmetric(
                    insertion: slides ? .offset(x: side * step * direction) : .opacity,
                    removal: .identity
                )
            )
            .allowsHitTesting(isShown)
            .accessibilityHidden(!isShown)
    }

    /// `space`'s pins in their line, or, while the Space is locked, the
    /// room they keep.
    @ViewBuilder private func pins(of space: SpaceModel) -> some View {
        if model.spaceAccess.isLocked(space) {
            BrowserLayoutBrowsingStandIn(kind: .pinnedTabs, form: form, isLocked: true)
        } else if let window = model.browser.windowModel {
            let context = listContext(space: space, window: window)
            // The piece stands as long as its cells; a narrow row squeezes it
            // and the pins scroll.
            if form.isAcross {
                ScrollView(.horizontal, showsIndicators: false) {
                    tiles(context)
                        .frame(maxHeight: .infinity)
                }
                .modifier(BrowserLayoutPlainScrollEdges())
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    tiles(context)
                        .frame(maxWidth: .infinity)
                }
                .modifier(BrowserLayoutPlainScrollEdges())
            }
        }
    }

    private func tiles(_ context: BrowserSidebarListContext) -> some View {
        let shownID = context.window.shownTabID(in: context.space.id)
        var arrangement = arrangement
        let pins = context.space.shownPins.count
        arrangement.opensPlace =
            !showsPlaces && pins > 0 && pins < holds && model.sidebarInteraction.carriesTab(into: context.space)
        let cornerRadius = arrangement.run?.cornerRadius ?? BrowserLayoutPlan.plateRadius
        return BrowserPinnedTabsDropSection(context: context)
            .environment(\.browserPinnedTabArrangement, arrangement)
            .environment(\.browserSidebarSelectionStage, stage)
            .environment(\.browserTabPreviewStandsInBar, !form.isInSide)
            .environment(model.sidebarInteraction)
            // The tiles hand their backgrounds here, under their icons, as
            // the sidebar's hand them to the Space, so each Space's page
            // carries its own.
            .backgroundPreferenceValue(BrowserSidebarTileUnderlay.self) { tiles in
                BrowserLayoutPinSurfaces(
                    tiles: tiles, selectedID: shownID, cornerRadius: cornerRadius,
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

/// The ends of a line of pins, which keep each Space's page in the piece:
/// cut clean at rest, and while a swipe slides the pages through them,
/// faded over a short reach, so a page leaves and comes into view softly.
/// The fade grows as a slide leaves a Space and shrinks as it reaches the
/// next, so pins at rest stand whole at the piece's ends.
private struct BrowserLayoutPinStripEnds: ViewModifier, Animatable {
    // MARK: - Static Variables

    /// How far each end fades halfway through a slide.
    private static let fadeWidth: CGFloat = 16

    // MARK: - Variables

    /// How many Spaces the swipes have carried the pins across, whole at
    /// rest.
    nonisolated var travel: CGFloat
    /// Whether the pages slide, rather than rest or fade in place.
    let softens: Bool

    nonisolated var animatableData: CGFloat {
        get { travel }
        set { travel = newValue }
    }

    // MARK: - Actions - Drawing

    func body(content: Content) -> some View {
        // Full a sixth of the way into a slide, until a sixth before its end.
        let fade = softens ? Self.fadeWidth * min(1, 2 * abs(sin(.pi * travel))) : 0
        content.mask {
            HStack(spacing: 0) {
                LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing)
                    .frame(width: fade)
                Rectangle()
                LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                    .frame(width: fade)
            }
            // The ends are alike, so the mask reads the same either way.
            .environment(\.layoutDirection, .leftToRight)
        }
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
