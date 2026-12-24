import SwiftUI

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
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.browserWindowControlsCenterY) private var windowControlsCenterY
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
        .onGeometryChange(for: CGRect.self) {
            $0.frame(in: .global)
        } action: {
            session.stage = ($0, layoutDirection)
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
        .onAppear {
            session.begin(over: model)
            isFocused = true
        }
        // Another app in front takes the pointer's release with it.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in
            session.cancelGesture()
        }
        // A change made elsewhere, in another window's editor, the Layout
        // menu or Settings, ends the drag and starts Undo over.
        .onChange(of: session.shown?.revision) { session.follow() }
        // Tab picks a piece, and past the last goes on to the controls; the
        // arrow keys along its row or column move it, or the button picked in
        // it among its group's, and Delete takes it out; Escape puts one
        // thing away at a time before it closes.
        .onKeyPress(.tab, phases: .down) { press in
            guard session.takesChanges, session.drag == nil else { return .ignored }
            return session.selectNext(backwards: press.modifiers.contains(.shift), wraps: false) ? .handled : .ignored
        }
        .onMoveCommand { direction in
            guard session.drag == nil else { return }
            session.stepSelection(
                backwards: direction == .up || direction == (layoutDirection == .leftToRight ? .left : .right),
                isAcross: direction == .left || direction == .right)
        }
        .onDeleteCommand { session.removeSelection() }
        .onExitCommand(perform: escape)
        // Escape reaches the editor even where nothing in it holds the
        // keyboard.
        .background {
            Button("Close", action: escape)
                .keyboardShortcut(.cancelAction)
                .opacity(0)
                .accessibilityHidden(true)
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
                    BrowserLayoutEditorEdgeGrip(session: session, edge: zone.edge)
                        .frame(width: zone.rect.width, height: zone.rect.height)
                        .offset(x: zone.rect.minX, y: zone.rect.minY)
                }
            }
            BrowserLayoutEditorCanvasView(
                session: session, pieces: pieces.lifted, layout: session.shown,
                measure: measure(size: frame.size, extensionPins: pieces.extensionPins),
                selection: session.selection, button: session.pickedButton, takesChanges: pieces.editor != nil,
                samples: samples, corners: BrowserDeviceAppearanceStore.shared.cornerRadius,
                followsEdge: session.edgeDrag != nil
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
        .overlayPreferenceValue(BrowserLayoutGroupPictureButton.LiftKey.self) { lift in
            if let lift { liftedButton(lift) }
        }
        // Everything here stands on the Space's colours, so it wears the
        // Space's ink, as the sidebar does.
        .modifier(SpacePagerColorScheme(spaces: pieces.sidebar.availableSpaces, shown: model.browser.shownSpace))
        .animation(CrestMotion.collection.unlessReducingMotion(reduceMotion), value: session.shown)
    }

    /// The button carried in a group's picture, where the pointer has it. Let
    /// go, it goes on the picture's own motion from there to its place. The
    /// two are one frame over the picture, which itself stands still, so a
    /// place that changes on the way only turns that one motion.
    private func liftedButton(_ lift: BrowserLayoutGroupPictureButton.Lift) -> some View {
        GeometryReader { proxy in
            let picture = proxy[lift.picture]
            BrowserLayoutGroupPictureButton(button: lift.button, isPicked: lift.isPicked, size: lift.frame.size)
                .environment(\.layoutDirection, layoutDirection)
                .offset(x: lift.frame.minX, y: lift.frame.minY)
                .animation(
                    lift.isCarried ? nil : CrestMotion.dragReorder.unlessReducingMotion(reduceMotion), value: lift.frame
                )
                .offset(x: picture.minX, y: picture.minY)
        }
        .environment(\.layoutDirection, .leftToRight)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Puts one thing away, or closes the editor once nothing is left to.
    private func escape() {
        if !session.stepBack() { model.chrome.closeLayoutEditor() }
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
            isResizing: session.edgeDrag?.edge == side.region.edge,
            hoverChanged: { _ in },
            content: { Color.clear }
        )
        .frame(width: rect.width, height: rect.height)
        .offset(x: rect.minX, y: rect.minY)
    }

    /// Whether the piece picked stands within `rect`, a side, and shows
    /// the grabber on its trailing edge that sizes its columns.
    private func sizesColumns(within rect: CGRect) -> Bool {
        guard let id = session.selection, session.pickedButton == nil,
            let placement = session.frames.placement(of: id)
        else { return false }
        return placement.columns != nil && rect.contains(CGPoint(x: placement.frame.midX, y: placement.frame.midY))
    }

    /// The handle on each open region's inner edge, which drags a side's width
    /// or a bar's rows. Clicked, it picks its region. A region its handle's
    /// drag has closed keeps the handle, at the window's edge, so the drag can
    /// open it again.
    private func regionHandles(plan: BrowserLayoutPlan, frame: BrowserLayoutEditorFrame) -> some View {
        let drag = session.edgeDrag
        let edges = LayoutEdge.all.filter { edge in
            plan.region(along: edge) != nil || (drag?.edge == edge && drag?.opens == false)
        }
        return ZStack(alignment: .topLeading) {
            ForEach(edges, id: \.tag) { edge in
                if let region = plan.region(along: edge) ?? session.shown?.regions.first(where: { $0.edge == edge }) {
                    // A piece picked down the side sizes its columns from its
                    // own trailing edge, a few points in, so the side's
                    // steps aside.
                    let stepsAside = edge.isSide && sizesColumns(within: frame.rect(of: edge))
                    BrowserLayoutEditorRegionHandle(
                        session: session, region: region, depth: depth(of: edge, in: plan)
                    )
                    .position(frame.handle(along: edge))
                    .opacity(stepsAside ? 0 : 1)
                    .allowsHitTesting(!stepsAside)
                }
            }
        }
        .frame(width: frame.size.width, height: frame.size.height, alignment: .topLeading)
    }

    /// How deep the region along `edge` stands in the window, which a drag of
    /// its edge starts from: a side's own width, not the narrower one a small
    /// window gives it here.
    private func depth(of edge: LayoutEdge, in plan: BrowserLayoutPlan) -> CGFloat {
        if edge.isSide { return shownWidth(of: plan.side(along: edge), in: plan) }
        return plan.bar(along: edge)?.height ?? 0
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
            plan: plan, size: size, primaryWidth: shownWidth(of: plan.primary, in: plan),
            secondaryWidth: shownWidth(of: plan.secondary, in: plan), dragged: session.edgeDrag)
    }

    /// Where any layout stands in the editor in a window `size` large, which
    /// the canvas asks of each draft it draws while a piece is carried or
    /// sized, with the piece whose edge follows its grabber as long as it
    /// reaches and the pinned extensions a cell for each of `extensionPins`.
    private func measure(size: CGSize, extensionPins: Int) -> BrowserLayoutEditorCanvas.Measuring {
        let primary = model.sidebarWidth
        let session = session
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
            let width = { (side: BrowserLayoutPlan.Side?) in
                Self.width(of: side, in: plan, sidebarWidth: primary, dragged: session.edgeDrag)
            }
            let frame = BrowserLayoutEditorFrame(
                plan: plan, size: size, primaryWidth: width(plan.primary), secondaryWidth: width(plan.secondary),
                dragged: session.edgeDrag)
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
                extensionPins: pieces.extensionPins, spaceCount: model.browser.availableSpaces.count))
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

    /// The width `side` lays its pieces out at in the window: the stop its
    /// edge has come to while it is dragged, each window's own for a wide
    /// sidebar, and otherwise the layout's.
    private func shownWidth(of side: BrowserLayoutPlan.Side?, in plan: BrowserLayoutPlan) -> CGFloat {
        Self.width(of: side, in: plan, sidebarWidth: model.sidebarWidth, dragged: session.edgeDrag)
    }

    private static func width(
        of side: BrowserLayoutPlan.Side?, in plan: BrowserLayoutPlan, sidebarWidth: CGFloat,
        dragged: BrowserLayoutEdgeDrag?
    ) -> CGFloat {
        guard let side else { return 0 }
        if let dragged, dragged.edge == side.region.edge { return CGFloat(dragged.stop.depth) }
        return side.edge == plan.primary?.edge ? plan.primaryWidth(keeping: sidebarWidth) : plan.secondaryWidth
    }
}
