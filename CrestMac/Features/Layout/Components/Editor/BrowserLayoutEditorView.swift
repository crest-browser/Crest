import SwiftUI

/// What an editable piece needs from the editor: the session it edits, and
/// the layout as the editor draws it, which a drag begun now aims by.
struct BrowserLayoutEditorContext {
    // MARK: - Variables

    let session: BrowserLayoutEditorSession
    let plan: BrowserLayoutPlan
    let frame: BrowserLayoutEditorFrame

    // MARK: - Actions - Dragging

    /// Picks `piece` up at `location`, in the press that began at `press`,
    /// aimed by the layout as the editor last drew it.
    @MainActor func lift(_ piece: LayoutPiece, at location: CGPoint, pressedAt press: CGPoint) {
        let (plan, frame) = session.drawn ?? (plan, frame)
        session.lift(
            piece, at: location, pressedAt: press,
            aim: BrowserLayoutEditorTargeting(plan: plan, frame: frame, frames: session.frames))
    }

    /// Moves the dragged piece to `location`, over where it would land there.
    @MainActor func move(to location: CGPoint) {
        session.move(to: location, over: session.target(at: location))
    }

    /// Lets the dragged piece go at `location`, where it settles into its
    /// slot.
    @MainActor func release(at location: CGPoint) {
        session.release(at: location, over: session.target(at: location))
    }
}

/// The window's layout in edit mode: every region drawn where it stands, its
/// pieces ready to be picked, dragged, removed or resized, with the editor's
/// controls standing straight on the page's place.
///
/// SwiftUI draws the regions, the tray and the handles; an AppKit canvas
/// draws the pieces and moves them on Core Animation, so carrying one keeps
/// up with the pointer.
///
/// The editor draws the layout itself, so it edits today's layout as well as
/// a customized one. Every change it makes is kept at once, so the window's
/// chrome is already in its new place when the editor closes.
struct BrowserLayoutEditorView: View {
    // MARK: - Static Variables

    static let space = "layoutEditor"

    // MARK: - Variables

    let model: BrowserRootModel
    let session: BrowserLayoutEditorSession
    let commandSurfaceNamespace: Namespace.ID

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.browserWindowControlsCenterY) private var windowControlsCenterY
    /// The width each side whose handle is dragged lays its pieces out at:
    /// the whole columns its edge has room for.
    @State private var widthDrafts: [LayoutEdge: CGFloat] = [:]
    @State private var widthStarts: [LayoutEdge: CGFloat] = [:]
    /// How wide each side draws while its handle is dragged: as far as the
    /// pointer reaches, so the handle stays under it.
    @State private var sideReaches: [LayoutEdge: CGFloat] = [:]
    /// The narrowest each dragged side may stand: a rail, or its narrowest
    /// wide width where a piece down it has no rail form.
    @State private var sideFloors: [LayoutEdge: CGFloat] = [:]
    /// The sides whose drag has gone past the narrowest they may stand.
    @State private var sidesAtFloor: Set<LayoutEdge> = []
    /// The layout revision each side's width drag began over. A drag the
    /// layout changed under stops until its handle is let go.
    @State private var widthRevisions: [LayoutEdge: Int64?] = [:]
    /// How far from the window's edge each closed edge's grip stood when its
    /// pull began, which the region it opens grows from.
    @State private var openingStarts: [LayoutEdge: CGFloat] = [:]
    /// The rows each bar had when its grabber's drag began.
    @State private var rowStarts: [LayoutEdge: Int] = [:]
    /// How deep each bar draws while its grabber is dragged: as far as the
    /// pointer reaches, so the grabber stays under it.
    @State private var barDepths: [LayoutEdge: CGFloat] = [:]
    /// How far each region's drag has gone past where its region stops
    /// growing or shrinking, which the drag sets aside, so turning back
    /// gives way at once.
    @State private var dragSlack: [LayoutEdge: CGFloat] = [:]
    /// The bars whose drag has gone past the rows their pieces keep.
    @State private var barsAtFloor: Set<LayoutEdge> = []
    @State private var windowControls = BrowserWindowControlsAnchor()
    @FocusState private var isFocused: Bool

    // MARK: - Actions - Presentation

    var body: some View {
        if let layout = session.opening ?? session.shown {
            editor(layout)
        }
    }

    private func editor(_ layout: DeviceLayout) -> some View {
        let plan = BrowserLayoutPlan(editing: layout).measured(by: model.browser.core)
        return GeometryReader { proxy in
            let frame = editorFrame(of: plan, size: proxy.size)
            BrowserRootSidebarContextReader(model: model) { context in
                BrowserLayoutRegionContent(
                    model: model, context: context, plan: plan, windowControls: windowControls,
                    commandSurfaceNamespace: commandSurfaceNamespace
                ) { pieces in
                    let editor = session.takesChanges ? editorContext(plan: plan, frame: frame) : nil
                    stage(plan: plan, frame: frame, pieces: pieces.editing(editor))
                }
            }
        }
        .coordinateSpace(.named(Self.space))
        .onGeometryChange(for: CGPoint.self) {
            $0.frame(in: .global).origin
        } action: {
            session.origin = $0
        }
        .background {
            // The editor keeps every press, so none moves the window.
            BrowserRootBackdrop(space: model.browser.shownSpace, spaces: model.browser.availableSpaces)
                .overlay { BrowserLayoutEditorWindowHold() }
        }
        .ignoresSafeArea()
        .focusable()
        .focusEffectDisabled()
        .focused($isFocused)
        .onAppear { isFocused = true }
        // A change made elsewhere, in another window's editor, the Layout
        // menu or Settings, ends the drag and starts Undo over.
        .onChange(of: session.shown?.revision) { session.follow() }
        // Tab picks a piece, the arrow keys along its row or column move it,
        // and Delete takes it out; Escape lets it go before it closes.
        .onKeyPress(.tab, phases: .down) { press in
            guard session.takesChanges, session.drag == nil else { return .ignored }
            session.selectNext(backwards: press.modifiers.contains(.shift))
            return .handled
        }
        .onMoveCommand { direction in
            guard session.drag == nil else { return }
            session.stepSelection(
                backwards: direction == .left || direction == .up,
                isAcross: direction == .left || direction == .right)
        }
        .onDeleteCommand { session.removeSelection() }
        .onExitCommand {
            if session.drag != nil {
                session.cancelDrag()
            } else if session.sizing != nil {
                session.cancelSizing()
            } else if session.selected != nil {
                session.selected = nil
            } else {
                model.chrome.closeLayoutEditor()
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Customize Layout"))
    }

    private func stage(plan: BrowserLayoutPlan, frame: BrowserLayoutEditorFrame, pieces: BrowserLayoutPieceContext)
        -> some View
    {
        let samples = samples(of: pieces)
        return ZStack(alignment: .topLeading) {
            // A click on the empty canvas lets go of what is picked.
            BrowserLayoutEditorEmptyCanvas(session: session)
            if let side = plan.primary {
                sideRegion(side, in: frame.side(side.edge))
            }
            if let side = plan.secondary {
                sideRegion(side, in: frame.side(side.edge))
            }
            BrowserLayoutEditorTray(
                model: model, session: session, pieces: pieces.lifted, editor: pieces.editor, room: frame.tray.size,
                samples: samples
            )
            // Carrying a piece leaves the tray's pictures alone.
            .equatable()
            // In the page's place. A piece dropped anywhere on it goes out
            // of the layout.
            .frame(width: frame.tray.width, height: frame.tray.height, alignment: .topLeading)
            .offset(x: frame.tray.minX, y: frame.tray.minY)
            if let shown = session.shown, pieces.editor != nil {
                ForEach(frame.closedEdges(of: shown), id: \.edge.tag) { zone in
                    BrowserLayoutEditorEdgeGrip(session: session, edge: zone.edge) { pull in
                        pullOpen(zone.edge, by: pull)
                    } release: { pull in
                        releaseOpen(zone.edge, by: pull)
                    }
                    .frame(width: zone.rect.width, height: zone.rect.height)
                    .offset(x: zone.rect.minX, y: zone.rect.minY)
                }
            }
            BrowserLayoutEditorCanvasView(
                session: session, pieces: pieces.lifted, layout: session.shown,
                measure: measure(size: frame.size, extensionPins: pieces.shownExtensionPins),
                selection: session.selection, takesChanges: pieces.editor != nil, samples: samples,
                followsEdge: !barDepths.isEmpty || !sideReaches.isEmpty
            )
            .frame(width: frame.size.width, height: frame.size.height)
            if pieces.editor != nil {
                regionHandles(plan: plan, frame: frame)
                ForEach(frame.handledCorners, id: \.tag) { corner in
                    cornerHandle(corner, frame: frame)
                }
            }
        }
        .frame(width: frame.size.width, height: frame.size.height, alignment: .topLeading)
        // Everything here stands on the Space's colours, so it wears the
        // Space's ink, as the sidebar does.
        .modifier(SpacePagerColorScheme(spaces: pieces.sidebar.availableSpaces, shown: model.browser.shownSpace))
        .animation(CrestMotion.collection.unlessReducingMotion(reduceMotion), value: session.shown)
    }

    // MARK: - Actions - Regions

    /// A side's surface; the canvas draws its section and its pieces.
    private func sideRegion(_ side: BrowserLayoutPlan.Side, in rect: CGRect) -> some View {
        BrowserRootSidebarSurfaceLayer(
            presentation: .docked,
            width: rect.width,
            edge: side.edge,
            space: model.browser.shownSpace,
            reduceTransparency: reduceTransparency,
            spaces: model.browser.availableSpaces,
            isRevealedByPointer: false,
            isResizing: widthDrafts[side.region.edge] != nil,
            isMorphing: false,
            hoverChanged: { _ in },
            content: { Color.clear }
        )
        .frame(width: rect.width, height: rect.height)
        .offset(x: rect.minX, y: rect.minY)
    }

    /// Whether the piece picked stands within `rect`, a side, and shows
    /// the grabber on its trailing edge that sizes its columns.
    private func sizesColumns(within rect: CGRect) -> Bool {
        guard case .piece(let id) = session.selected, let placement = session.frames.placement(of: id) else {
            return false
        }
        return placement.columns != nil && rect.contains(CGPoint(x: placement.frame.midX, y: placement.frame.midY))
    }

    /// The handle on each open region's inner edge: down a side's, which
    /// drags its width, and across a bar's, which drags its rows. Clicked,
    /// each picks its region.
    private func regionHandles(plan: BrowserLayoutPlan, frame: BrowserLayoutEditorFrame) -> some View {
        let sides = [(plan.primary, true), (plan.secondary, false)].compactMap { side, isPrimary in
            side.map { ($0, isPrimary) }
        }
        // A bar its grabber's drag has closed keeps the grabber, at the
        // window's edge, so the drag can open it again.
        let bars = LayoutEdge.all.filter { edge in
            !edge.isSide && (plan.bar(along: edge) != nil || (rowStarts[edge] != nil && openingStarts[edge] == nil))
        }
        return ZStack(alignment: .topLeading) {
            ForEach(sides, id: \.0.region.edge.tag) { side, isPrimary in
                let rect = frame.side(side.edge)
                BrowserLayoutEditorRegionHandle(session: session, region: side.region) { growth in
                    // A drag starts from the side's own width, not the
                    // narrower one a small window gives it here.
                    draftWidth(
                        of: side, by: growth, from: shownWidth(of: side, isPrimary: isPrimary, in: plan),
                        isPrimary: isPrimary)
                } endResize: {
                    commitWidth(of: side, isPrimary: isPrimary)
                }
                .readout(
                    widthDrafts[side.region.edge].map { width in
                        Text("^[\(BrowserLayoutGrid.count(ofSide: width)) column](inflect: true)")
                    },
                    isAtLimit: sidesAtFloor.contains(side.region.edge)
                )
                .onDisappear { dropWidth(of: side.region.edge) }
                .position(x: side.edge == .leading ? rect.maxX : rect.minX, y: rect.midY)
                // A piece picked down the side sizes its columns from its own
                // trailing edge, a few points in, so the side's steps aside.
                .opacity(sizesColumns(within: rect) ? 0 : 1)
                .allowsHitTesting(!sizesColumns(within: rect))
            }
            ForEach(bars, id: \.tag) { edge in
                let rect = frame.rect(of: edge)
                let rows = plan.bar(along: edge)?.rows.count ?? 0
                if let region = plan.bar(along: edge)?.region
                    ?? session.shown?.regions.first(where: { $0.edge == edge })
                {
                    BrowserLayoutEditorRegionHandle(session: session, region: region) { growth in
                        draftRows(along: edge, by: growth, from: rows)
                    } endResize: {
                        endRows(along: edge)
                    }
                    .readout(
                        rowStarts[edge] != nil ? Text("^[\(rows) row](inflect: true)") : nil,
                        isAtLimit: barsAtFloor.contains(edge)
                    )
                    .position(x: rect.midX, y: edge == .top ? rect.maxY : rect.minY)
                }
            }
        }
        .frame(width: frame.size.width, height: frame.size.height, alignment: .topLeading)
    }

    /// Gives the bar along `edge` rows, or takes them away down to none, as
    /// its grabber, or its closed edge's grip, is dragged `growth` toward the
    /// page, or away from it, from `rows`: the bar's edge follows the
    /// pointer, and each row comes in once the bar has room for it, as far
    /// as the rows its pieces keep, which shake when the drag goes past half
    /// the next.
    private func draftRows(along edge: LayoutEdge, by growth: CGFloat, from rows: Int) {
        guard let shown = session.shown else { return }
        let start = rowStarts[edge] ?? rows
        rowStarts[edge] = start
        let least = BrowserLayoutEdit.leastRows(of: edge, in: shown)
        let base = Self.depth(start)
        let reach =
            base
            + taking(
                growth, along: edge, within: Self.depth(least) - base...Self.depth(LayoutEdge.maximumBarRows) - base)
        let drafted = (least...LayoutEdge.maximumBarRows).last { Self.depth($0) <= reach + 0.5 }
        barDepths[edge] = reach
        // At its floor, past half the next row up: turned back, it gives way
        // at once and stops shaking.
        let isAtFloor =
            least > 0 && reach <= Self.depth(least) + 0.5
            && -(dragSlack[edge] ?? 0) > (Self.depth(least) - Self.depth(least - 1)) / 2
        if isAtFloor != barsAtFloor.contains(edge) {
            if isAtFloor {
                barsAtFloor.insert(edge)
                session.barHitFloor(edge)
            } else {
                barsAtFloor.remove(edge)
            }
        }
        session.draftRows(of: edge, drafted ?? start)
    }

    /// Keeps the rows the bar along `edge` was let go at: the nearest whole
    /// count to how deep the pointer left it, which it settles to.
    private func endRows(along edge: LayoutEdge) {
        if let reach = barDepths[edge], let shown = session.shown {
            let least = BrowserLayoutEdit.leastRows(of: edge, in: shown)
            let nearest = (least...LayoutEdge.maximumBarRows).min {
                abs(Self.depth($0) - reach) < abs(Self.depth($1) - reach)
            }
            if let nearest { session.draftRows(of: edge, nearest) }
        }
        rowStarts[edge] = nil
        dragSlack[edge] = nil
        barsAtFloor.remove(edge)
        withAnimation(CrestMotion.collection.unlessReducingMotion(reduceMotion)) {
            barDepths[edge] = nil
            session.endRows()
        }
    }

    /// How deep a bar of `rows` rows stands.
    private static func depth(_ rows: Int) -> CGFloat {
        BrowserLayoutPlan.barHeight(rows: rows)
    }

    /// `growth` less the slack the drag along `edge` has set aside, kept
    /// within `range`: what the drag went past either end of it is set
    /// aside, so the drag turns back from the end, not from where the
    /// pointer went.
    private func taking(_ growth: CGFloat, along edge: LayoutEdge, within range: ClosedRange<CGFloat>) -> CGFloat {
        let reach = growth - (dragSlack[edge] ?? 0)
        let kept = min(range.upperBound, max(range.lowerBound, reach))
        if kept != reach { dragSlack[edge, default: 0] += reach - kept }
        return kept
    }

    /// Opens the closed region along `edge` as its grip is pulled `pull`
    /// inward: a side as wide as the pointer reaches, or a bar a row for
    /// each the pointer passes half of.
    private func pullOpen(_ edge: LayoutEdge, by pull: CGFloat) {
        // The grabber stands short of the window's edge, which the region
        // grows from.
        let start = openingStarts[edge] ?? BrowserLayoutEditorEdgeGrip.edgeInset
        openingStarts[edge] = start
        let depth = start + pull
        guard edge.isSide else {
            draftRows(along: edge, by: depth, from: 0)
            return
        }
        let isOpen = depth >= CGFloat(LayoutEdge.railMinimumWidth) / 2
        let width = taking(depth, along: edge, within: 0...CGFloat(LayoutEdge.wideMaximumWidth))
        // The side's edge follows the pointer, its columns coming in once
        // it has room for them.
        sideReaches[edge] = isOpen ? max(width, CGFloat(LayoutEdge.railMinimumWidth)) : nil
        settle(edge, at: isOpen ? BrowserLayoutGrid.fitting(width) : nil)
        session.draftOpening(edge, isOpen: isOpen)
    }

    /// Keeps the region a grip's pull opened: a bar at the rows it was let
    /// go at, and a side at the width, settled to a rail's or a side's.
    private func releaseOpen(_ edge: LayoutEdge, by pull: CGFloat) {
        openingStarts[edge] = nil
        guard edge.isSide else { return endRows(along: edge) }
        dragSlack[edge] = nil
        let reach = sideReaches[edge]
        // Let go, the side glides to the width nearest its edge.
        withAnimation(CrestMotion.collection.unlessReducingMotion(reduceMotion)) {
            sideReaches[edge] = nil
            widthDrafts[edge] = nil
            guard session.opening != nil else { return }
            let width = reach.map { BrowserLayoutGrid.settled($0) } ?? CGFloat(LayoutEdge.standardSideWidth)
            session.endOpening(edge, extent: Double(width))
        }
    }

    /// The handle at `corner`'s inner tip, which gives the corner to its
    /// side, its bar or itself, and clicked, picks it.
    private func cornerHandle(_ corner: LayoutCorner, frame: BrowserLayoutEditorFrame) -> some View {
        BrowserLayoutEditorCornerHandle(session: session, corner: corner, owner: frame.owners[corner] ?? .side) {
            owner in
            session.give(corner, to: owner)
        }
        .position(frame.handle(of: corner))
    }

    // MARK: - Actions - Dragging

    private func editorContext(plan: BrowserLayoutPlan, frame: BrowserLayoutEditorFrame) -> BrowserLayoutEditorContext {
        BrowserLayoutEditorContext(session: session, plan: plan, frame: frame)
    }

    // MARK: - Actions - Measuring

    /// The editor's regions for `plan` in a window `size` large.
    private func editorFrame(of plan: BrowserLayoutPlan, size: CGSize) -> BrowserLayoutEditorFrame {
        BrowserLayoutEditorFrame(
            plan: plan, size: size, primaryWidth: shownWidth(of: plan.primary, isPrimary: true, in: plan),
            secondaryWidth: shownWidth(of: plan.secondary, isPrimary: false, in: plan), sideReaches: sideReaches,
            barDepths: barDepths)
    }

    /// Where any layout stands in the editor in a window `size` large, which
    /// the canvas asks of each draft it draws while a piece is carried or
    /// sized, with the piece whose edge follows its grabber as long as it
    /// reaches and the pinned extensions a cell for each of `extensionPins`.
    private func measure(size: CGSize, extensionPins: Int) -> BrowserLayoutEditorCanvas.Measuring {
        let primary = model.sidebarWidth
        let drafts = widthDrafts
        let sideReaches = sideReaches
        let barDepths = barDepths
        let pinnedGrid = pinnedGrid
        let pinnedRows = pinnedGrid.map { (tile: $0.tileHeight, spacing: $0.tileSpacing) }
        // A piece holds every Space's pins, so no size holds fewer than the
        // most any Space has.
        let mostPins = model.browser.availableSpaces.map(\.shownPins.count).max() ?? 0
        let spaceCount = model.browser.availableSpaces.count
        let titleLine = windowControlsCenterY
        let blockGap = BrowserLayoutPlan.blockGap
        return { @MainActor layout, stretch in
            let plan = BrowserLayoutPlan(editing: layout).measured(by: model.browser.core)
            let primaryWidth = plan.primary.map { drafts[$0.region.edge] ?? plan.primaryWidth(keeping: primary) } ?? 0
            let secondaryWidth = plan.secondary.map { drafts[$0.region.edge] ?? plan.secondaryWidth } ?? 0
            let frame = BrowserLayoutEditorFrame(
                plan: plan, size: size, primaryWidth: primaryWidth, secondaryWidth: secondaryWidth,
                sideReaches: sideReaches, barDepths: barDepths)
            return .init(
                plan: plan, frame: frame,
                frames: BrowserLayoutEditorFrames(
                    plan: plan, frame: frame, core: model.browser.core,
                    pinnedHeight: pinnedGrid.map { Self.height(of: $0, in: layout) },
                    pinnedRows: pinnedRows, pinCount: pinnedGrid?.ids.count ?? 0, mostPins: mostPins,
                    extensionPins: extensionPins, spaceCount: spaceCount, titleLine: titleLine, blockGap: blockGap,
                    stretch: stretch))
        }
    }

    /// How each component stands down a sidebar as a piece of it starts,
    /// with the shown Space's pinned tabs in as many rows as a piece of
    /// them starts with and its pinned extensions a cell each, as `pieces`
    /// counts them.
    private func samples(of pieces: BrowserLayoutPieceContext) -> BrowserLayoutComponentSamples {
        let grid = pinnedGrid
        let holds = BrowserLayoutComponentSamples.columnPiece(of: .pinnedTabs).units
        return BrowserLayoutComponentSamples(
            frames: BrowserLayoutEditorFrames(
                core: model.browser.core,
                pinnedHeight: grid.map {
                    BrowserPinnedTabArrangement(holds: holds, showsPlaces: true).arranging($0).height
                },
                pinnedRows: grid.map { (tile: $0.tileHeight, spacing: $0.tileSpacing) }, pinCount: grid?.ids.count ?? 0,
                extensionPins: pieces.shownExtensionPins, spaceCount: model.browser.availableSpaces.count))
    }

    /// The shown Space's pinned tabs as the sidebar lays them out, or nil
    /// while no Space shows.
    private var pinnedGrid: BrowserPinnedTabReorderLayout? {
        guard let space = model.browser.shownSpace else { return nil }
        var grid = BrowserPinnedTabReorderLayout(ids: space.shownPins.map { .tab($0.id) })
            .applyingPreferences(width: BrowserChromeLayout.sidebarIdealWidth, touch: false)
        grid.tileSpacing = BrowserSidebarDensity.current.pinSpacing
        return grid
    }

    /// How tall `grid` stands down a wide side of `layout`: as many rows as
    /// its piece holds, or its pins need where they outrun them.
    private static func height(of grid: BrowserPinnedTabReorderLayout, in layout: DeviceLayout) -> CGFloat {
        let piece = layout.regions.flatMap(\.items).flatMap(BrowserLayoutPlan.pieces).first(
            where: \.kind.role.standsAsPins)
        return BrowserPinnedTabArrangement(holds: piece.map { Int($0.units) }, showsPlaces: true).arranging(grid).height
    }

    // MARK: - Actions - Widths

    /// The width a side draws at: a draft while its handle is dragged, each
    /// window's own for a wide sidebar, and otherwise the layout's.
    /// The width `side` takes in the window, which the editor gives it too
    /// while the window has room: a dragged width, or the width it draws at.
    private func shownWidth(of side: BrowserLayoutPlan.Side?, isPrimary: Bool, in plan: BrowserLayoutPlan) -> CGFloat {
        guard let side else { return 0 }
        if let draft = widthDrafts[side.region.edge] { return draft }
        return isPrimary ? plan.primaryWidth(keeping: model.sidebarWidth) : plan.secondaryWidth
    }

    /// Widens `side` from `width` by `growth`, how far its handle has been
    /// dragged toward the page, or narrows it for less than nothing: its
    /// edge follows the pointer, and its pieces lay out at each count of
    /// columns once the side has room for it, as a bar's rows come in. A
    /// side holding a piece with no rail form stops at its narrowest wide
    /// width, which shakes those pieces when the drag goes past half the
    /// way to a rail.
    private func draftWidth(of side: BrowserLayoutPlan.Side, by growth: CGFloat, from width: CGFloat, isPrimary: Bool) {
        let edge = side.region.edge
        let revision = session.shown?.revision
        guard widthRevisions[edge] == nil || widthRevisions[edge] == revision else {
            sideReaches[edge] = nil
            widthDrafts[edge] = nil
            session.endExtent()
            return
        }
        widthRevisions[edge] = revision
        let start = widthStarts[edge] ?? width
        widthStarts[edge] = start
        let range = Self.widthRange(isPrimary: isPrimary)
        let floor = sideFloors[edge] ?? sideFloor(of: edge, in: range)
        sideFloors[edge] = floor
        let reach = start + taking(growth, along: edge, within: floor - start...range.upperBound - start)
        sideReaches[edge] = reach
        let rail = CGFloat(LayoutEdge.railMinimumWidth)
        let isAtFloor = floor > rail && reach <= floor + 0.5 && -(dragSlack[edge] ?? 0) > (floor - rail) / 2
        if isAtFloor != sidesAtFloor.contains(edge) {
            if isAtFloor {
                sidesAtFloor.insert(edge)
                session.sideHitFloor(edge)
            } else {
                sidesAtFloor.remove(edge)
            }
        }
        let fits = Self.closes(at: reach, from: floor) ? 0 : BrowserLayoutGrid.fitting(reach, in: range, from: floor)
        guard fits != widthDrafts[edge] else { return }
        session.draftExtent(of: edge, Double(fits))
        settle(edge, at: fits)
    }

    /// The narrowest the side along `edge` goes as its handle is dragged:
    /// closed where it holds nothing, else a rail where its pieces take a
    /// rail's form, else the narrowest wide side within `range`.
    private func sideFloor(of edge: LayoutEdge, in range: ClosedRange<CGFloat>) -> CGFloat {
        if session.allowsClosing(edge) { return 0 }
        return session.allowsRail(edge)
            ? CGFloat(LayoutEdge.railMinimumWidth) : BrowserLayoutGrid.narrowestWide(in: range)
    }

    /// Whether a side dragged to `reach` closes: one that may, short of half
    /// a rail, as an edge's grip opens one past it.
    private static func closes(at reach: CGFloat, from floor: CGFloat) -> Bool {
        floor == 0 && reach < CGFloat(LayoutEdge.railMinimumWidth) / 2
    }

    /// The widths a side may take: the sidebar's, which keeps each window's
    /// own width, no narrower or wider than a window lets it go, or a wide
    /// side's.
    private static func widthRange(isPrimary: Bool) -> ClosedRange<CGFloat> {
        isPrimary
            ? BrowserChromeLayout.sidebarMinimumWidth...BrowserChromeLayout.sidebarMaximumWidth
            : BrowserLayoutGrid.wideRange
    }

    /// Lays the side along `edge` out `width` wide while it is dragged,
    /// moving to each new count of columns as a piece moves to its new place.
    private func settle(_ edge: LayoutEdge, at width: CGFloat?) {
        guard widthDrafts[edge] != width else { return }
        withAnimation(CrestMotion.collection.unlessReducingMotion(reduceMotion)) {
            widthDrafts[edge] = width
        }
    }

    /// Settles a dragged side at the width nearest where its edge was let
    /// go, a rail or a wide side, as a layout change Undo takes back, and
    /// glides it there. A wide sidebar keeps each window's own width, which
    /// its edge sets outside the editor, so a drag that leaves it wide
    /// sets that width.
    private func commitWidth(of side: BrowserLayoutPlan.Side, isPrimary: Bool) {
        let edge = side.region.edge
        let reach = sideReaches[edge]
        let floor = sideFloors[edge] ?? CGFloat(LayoutEdge.railMinimumWidth)
        widthStarts[edge] = nil
        dragSlack[edge] = nil
        sideFloors[edge] = nil
        sidesAtFloor.remove(edge)
        let began = widthRevisions.removeValue(forKey: edge)
        withAnimation(CrestMotion.collection.unlessReducingMotion(reduceMotion)) {
            sideReaches[edge] = nil
            let draft = widthDrafts.removeValue(forKey: edge)
            if let reach, draft != nil, began == session.shown?.revision {
                let settled =
                    Self.closes(at: reach, from: floor)
                    ? 0 : BrowserLayoutGrid.settled(reach, in: Self.widthRange(isPrimary: isPrimary), from: floor)
                keepWidth(of: edge, Double(settled), isPrimary: isPrimary)
            }
            session.endExtent()
        }
    }

    /// Keeps the side along `edge` `width` wide. The side drawn while its
    /// handle is dragged may wear the other form, so the layout kept says
    /// which it has.
    private func keepWidth(of edge: LayoutEdge, _ width: Double, isPrimary: Bool) {
        guard isPrimary, width >= Double(LayoutEdge.wideMinimumWidth) else {
            session.setWidth(of: edge, to: width)
            return
        }
        if session.shown.map({ BrowserLayoutEdit.isRail(edge, in: $0) }) == true {
            session.setWidth(of: edge, to: Double(LayoutEdge.standardSideWidth))
        }
        // A wide sidebar keeps the person's own width, as dragging its edge
        // outside the editor does, and new windows open with it.
        if let committed = model.commitSidebarWidth(CGFloat(width)) {
            BrowserRootSidebarWidthPersistence.write(Double(committed))
        }
    }

    /// Lets go of a side's dragged width without settling it, when its handle
    /// goes before the drag ends.
    private func dropWidth(of edge: LayoutEdge) {
        widthStarts[edge] = nil
        dragSlack[edge] = nil
        widthRevisions[edge] = nil
        widthDrafts[edge] = nil
        sideReaches[edge] = nil
        sideFloors[edge] = nil
        sidesAtFloor.remove(edge)
        session.endExtent()
    }
}
