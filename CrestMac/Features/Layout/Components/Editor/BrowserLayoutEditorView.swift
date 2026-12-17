import SwiftUI

/// What an editable piece needs from the editor: the session it edits, and
/// the layout as the editor draws it, which a drag begun now aims by.
struct BrowserLayoutEditorContext {
    // MARK: - Variables

    let session: BrowserLayoutEditorSession
    let plan: BrowserLayoutPlan
    let frame: BrowserLayoutEditorFrame

    // MARK: - Actions - Dragging

    /// Picks `piece` up at `location`, in the press that began at `press`.
    @MainActor func lift(_ piece: LayoutPiece, at location: CGPoint, pressedAt press: CGPoint) {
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
/// pieces wiggling, ready to be dragged, removed or resized, with the page
/// resting behind them and the editor's bar floating over it.
///
/// The editor draws the layout itself, so it edits today's layout as well as
/// a customized one. Every change it makes is kept at once, so the window's
/// chrome is already in its new place when the editor closes.
struct BrowserLayoutEditorView: View {
    // MARK: - Static Variables

    static let space = "layoutEditor"
    /// The widest a floating piece draws away from the layout.
    private static let floatingWidest: CGFloat = 220

    // MARK: - Variables

    let model: BrowserRootModel
    let session: BrowserLayoutEditorSession
    let commandSurfaceNamespace: Namespace.ID
    let tabPromotionNamespace: Namespace.ID

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var widthDrafts: [LayoutEdge: CGFloat] = [:]
    @State private var widthStarts: [LayoutEdge: CGFloat] = [:]
    /// The layout revision each side's width drag began over. A drag the
    /// layout changed under stops until its handle is let go.
    @State private var widthRevisions: [LayoutEdge: Int64?] = [:]
    @State private var windowControls = BrowserWindowControlsAnchor()
    @FocusState private var isFocused: Bool

    // MARK: - Actions - Presentation

    var body: some View {
        if let layout = session.rendered {
            editor(layout)
        }
    }

    private func editor(_ layout: DeviceLayout) -> some View {
        let plan = BrowserLayoutPlan(editing: layout)
        return GeometryReader { proxy in
            let frame = BrowserLayoutEditorFrame(
                plan: plan, size: proxy.size, primaryWidth: shownWidth(of: plan.primary, isPrimary: true, in: plan),
                secondaryWidth: shownWidth(of: plan.secondary, isPrimary: false, in: plan))
            BrowserRootSidebarContextReader(model: model) { context in
                BrowserLayoutRegionContent(
                    model: model, context: context, plan: plan, windowControls: windowControls,
                    commandSurfaceNamespace: commandSurfaceNamespace
                ) { pieces in
                    let editor = session.takesChanges ? editorContext(plan: plan, frame: frame) : nil
                    canvas(plan: plan, frame: frame, pieces: pieces.editing(editor))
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
            } else if session.selection != nil {
                session.selection = nil
            } else {
                model.chrome.closeLayoutEditor()
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Customize Layout"))
    }

    private func canvas(plan: BrowserLayoutPlan, frame: BrowserLayoutEditorFrame, pieces: BrowserLayoutPieceContext)
        -> some View
    {
        ZStack(alignment: .topLeading) {
            BrowserLayoutEditorTray(model: model, session: session, pieces: pieces.lifted, editor: pieces.editor)
                // As tall as it needs, in the middle of the page, which
                // takes a piece dropped anywhere on it out of the layout.
                .frame(maxHeight: frame.tray.height)
                .frame(width: frame.tray.width, height: frame.tray.height)
                .offset(x: frame.tray.minX, y: frame.tray.minY)
            // An edge a dragged piece is opening shows its bar instead.
            if let rendered = session.rendered, pieces.editor != nil {
                ForEach(frame.closedEdges(of: rendered), id: \.edge.tag) { zone in
                    BrowserLayoutEditorEdgeGrip(
                        edge: zone.edge, isDragging: session.drag != nil,
                        isTargeted: session.drag?.target == .openEdge(zone.edge)
                    )
                    .frame(width: zone.rect.width, height: zone.rect.height)
                    .offset(x: zone.rect.minX, y: zone.rect.minY)
                }
            }
            if let side = plan.primary {
                sideRegion(side, in: frame.side(side.edge), pieces: pieces, isPrimary: true)
            }
            if let side = plan.secondary {
                sideRegion(side, in: frame.side(side.edge), pieces: pieces, isPrimary: false)
            }
            if let bar = plan.top {
                barRegion(bar, in: frame.top, pieces: pieces)
            }
            if let bar = plan.bottom {
                barRegion(bar, in: frame.bottom, pieces: pieces)
            }
            ForEach(plan.ownCorners, id: \.corner.tag) { corner in
                if let bar = plan.bar(along: corner.corner.bar) {
                    cornerRegion(corner, bar: bar, in: frame.rect(of: corner.corner), pieces: pieces)
                }
            }
            if pieces.editor != nil {
                regionMenus(plan: plan, frame: frame)
                ForEach(frame.handledCorners, id: \.tag) { corner in
                    cornerHandle(corner, frame: frame)
                }
            }
        }
        .frame(width: frame.size.width, height: frame.size.height, alignment: .topLeading)
        // Everything here stands on the Space's colours, so it wears the
        // Space's ink, as the sidebar does.
        .modifier(SpacePagerColorScheme(spaces: pieces.sidebar.availableSpaces, shown: model.browser.shownSpace))
        .animation(CrestMotion.collection.unlessReducingMotion(reduceMotion), value: session.rendered)
        .animation(CrestMotion.hover.unlessReducingMotion(reduceMotion), value: session.drag?.target)
        // The carried piece follows the pointer, outside the layout's own
        // motion.
        .overlay(alignment: .topLeading) {
            floatingPiece(plan: plan, pieces: pieces, in: frame.size)
                .modifier(
                    SpacePagerColorScheme(spaces: pieces.sidebar.availableSpaces, shown: model.browser.shownSpace))
        }
    }

    /// How far a region's section stands in from the region's edges, so
    /// two side by side stand apart.
    private static let sectionInset: CGFloat = 2
    /// The section's corners, round the plates inside it at the region's
    /// padding.
    private static let sectionShape = RoundedRectangle(
        cornerRadius: BrowserLayoutEditablePiece<EmptyView>.plateRadius + BrowserLayoutPlan.padding
            - sectionInset,
        style: .continuous)

    /// The outline of the region along `edge`, washed while the dragged
    /// piece would land in it.
    private func section(_ edge: LayoutEdge) -> some View {
        let isTargeted = session.drag?.target?.edge == edge && session.drag?.problem == nil
        return section(isTargeted: isTargeted)
    }

    private func section(isTargeted: Bool) -> some View {
        Self.sectionShape
            .fill(isTargeted ? CrestColor.hover : .clear)
            .overlay { Self.sectionShape.strokeBorder(CrestBrandTheme.line, lineWidth: CrestLayout.hairline) }
            .padding(Self.sectionInset)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// Each open region's menu, in the band round the tray beside it.
    private func regionMenus(plan: BrowserLayoutPlan, frame: BrowserLayoutEditorFrame) -> some View {
        let regions =
            [plan.primary?.region, plan.secondary?.region, plan.top?.region, plan.bottom?.region].compactMap { $0 }
        return ForEach(regions, id: \.edge.tag) { region in
            BrowserLayoutEditorRegionMenu(session: session, region: region)
                .position(frame.bandCenter(along: region.edge))
        }
    }

    // MARK: - Actions - Regions

    private func sideRegion(
        _ side: BrowserLayoutPlan.Side, in rect: CGRect, pieces: BrowserLayoutPieceContext, isPrimary: Bool
    ) -> some View {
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
            content: {
                BrowserLayoutSideContent(
                    side: side, context: pieces, holdsPager: false, tabPromotionNamespace: tabPromotionNamespace)
            }
        )
        .overlay { section(side.region.edge) }
        .overlay(alignment: side.edge == .leading ? .trailing : .leading) {
            if pieces.editor != nil {
                BrowserLayoutEditorWidthHandle { translation in
                    // A drag starts from the side's own width, not the
                    // narrower one a small window gives it here.
                    draftWidth(
                        of: side, by: translation, from: shownWidth(of: side, isPrimary: isPrimary, in: pieces.plan))
                } end: {
                    commitWidth(of: side, isPrimary: isPrimary)
                }
                .onDisappear { dropWidth(of: side.region.edge) }
            }
        }
        .frame(width: rect.width, height: rect.height)
        .offset(x: rect.minX, y: rect.minY)
    }

    private func barRegion(_ bar: BrowserLayoutPlan.Bar, in rect: CGRect, pieces: BrowserLayoutPieceContext)
        -> some View
    {
        BrowserLayoutBarView(bar: bar, context: pieces)
            .frame(width: rect.width, height: rect.height)
            .background { section(bar.region.edge) }
            .offset(x: rect.minX, y: rect.minY)
    }

    /// A corner of its own: its row of pieces, marked off from the side and
    /// the bar it stands between.
    private func cornerRegion(
        _ corner: LayoutCornerRegion, bar: BrowserLayoutPlan.Bar, in rect: CGRect, pieces: BrowserLayoutPieceContext
    ) -> some View {
        BrowserLayoutCornerView(corner: corner, bar: bar, context: pieces)
            .frame(width: rect.width, height: rect.height)
            .background {
                let isTargeted: Bool = {
                    guard case .corner(corner.corner, _) = session.drag?.target else { return false }
                    return session.drag?.problem == nil
                }()
                section(isTargeted: isTargeted)
            }
            .offset(x: rect.minX, y: rect.minY)
    }

    /// The handle at `corner`'s inner tip, which gives the corner to its
    /// side, its bar or itself.
    private func cornerHandle(_ corner: LayoutCorner, frame: BrowserLayoutEditorFrame) -> some View {
        let point = frame.handle(of: corner)
        // A piece dropped on the handle of a corner not yet of its own.
        let isTargeted: Bool
        if case .corner(corner, _) = session.drag?.target, session.drag?.problem == nil {
            isTargeted = session.shown?.corners.contains { $0.corner == corner && $0.owner.holdsPieces } == false
        } else {
            isTargeted = false
        }
        return BrowserLayoutEditorCornerHandle(
            corner: corner, owner: frame.owners[corner] ?? .side, isDragging: session.drag != nil,
            isTargeted: isTargeted
        ) { owner in
            session.give(corner, to: owner)
        }
        .position(point)
    }

    // MARK: - Actions - Dragging

    private func editorContext(plan: BrowserLayoutPlan, frame: BrowserLayoutEditorFrame) -> BrowserLayoutEditorContext {
        BrowserLayoutEditorContext(session: session, plan: plan, frame: frame)
    }

    private var floatingShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: BrowserLayoutEditablePiece<EmptyView>.plateRadius, style: .continuous)
    }

    /// The piece carried or settling: in the shape of the slot it would land
    /// in, the place it was picked up from under the pointer, kept whole
    /// inside the window.
    @ViewBuilder private func floatingPiece(plan: BrowserLayoutPlan, pieces: BrowserLayoutPieceContext, in size: CGSize)
        -> some View
    {
        if let piece = session.drag?.piece ?? session.landing?.piece {
            let form = Self.form(of: piece.id, in: plan)
            let shape = floatingShape(of: piece, form: form)
            let problem = session.drag?.target == nil ? nil : session.drag?.problem
            BrowserLayoutPieceView(piece: piece, form: form ?? .bar, context: pieces.lifted)
                .frame(width: shape.width, height: shape.height)
                .clipShape(floatingShape)
                .background {
                    CrestSurfaceLayer(shape: floatingShape)
                        .overlay {
                            floatingShape.strokeBorder(
                                problem == nil ? CrestColor.subtleBorder : CrestColor.danger,
                                lineWidth: problem == nil ? CrestLayout.hairline : 1.5)
                        }
                }
                .crestElevation(session.drag == nil ? .control : .dragged)
                .scaleEffect(session.drag == nil ? 1 : 1.04)
                .overlay(alignment: .bottom) {
                    if let problem {
                        Text(problem.message)
                            .font(.caption)
                            .fixedSize()
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background { CrestSurfaceLayer(shape: Capsule()) }
                            .crestElevation(.control)
                            .offset(y: 30)
                    }
                }
                .position(floatingCenter(of: shape, in: size))
                .animation(
                    .spring(CrestMotion.dragReorderSpring).unlessReducingMotion(reduceMotion),
                    value: shape.size
                )
                .allowsHitTesting(false)
        }
    }

    /// Where the floating piece stands, as wide and tall as `rect`: settling,
    /// on its slot; carried, with the place it was picked up from under the
    /// pointer.
    private func floatingCenter(of rect: CGRect, in size: CGSize) -> CGPoint {
        guard let drag = session.drag else { return CGPoint(x: rect.midX, y: rect.midY) }
        let minX = min(max(drag.location.x - drag.grab.x * rect.width, 0), max(0, size.width - rect.width))
        let minY = min(max(drag.location.y - drag.grab.y * rect.height, 0), max(0, size.height - rect.height))
        return CGPoint(x: minX + rect.width / 2, y: minY + rect.height / 2)
    }

    /// The floating piece's frame: the slot's it would land in, and away
    /// from anywhere it would land, as it rests across a bar.
    private func floatingShape(of piece: LayoutPiece, form: BrowserLayoutPieceForm?) -> CGRect {
        if let landing = session.landing, session.drag == nil { return landing.frame }
        if form != nil, session.drag?.candidate != nil, let slot = session.slot { return slot }
        let units = piece.kind.controlUnits ?? Int(piece.kind.bar?.standard ?? piece.units)
        let width = min(BrowserLayoutPlan.span(max(1, units)), Self.floatingWidest)
        return CGRect(x: 0, y: 0, width: width, height: BrowserLayoutPlan.unit)
    }

    /// How the piece with `id` stands where `plan` places it, or nil where
    /// it places none.
    private static func form(of id: UUID, in plan: BrowserLayoutPlan) -> BrowserLayoutPieceForm? {
        let holds: (LayoutItem) -> Bool = { BrowserLayoutPlan.pieces(in: $0).contains { $0.id == id } }
        for side in [plan.primary, plan.secondary].compactMap({ $0 }) {
            guard let item = side.region.items.first(where: holds) else { continue }
            if side.isRail { return .rail }
            return BrowserLayoutPlan.row(item) == nil ? .column : .row
        }
        let bars = [plan.top, plan.bottom].compactMap { $0?.region.items }.joined()
        let corners = plan.ownCorners.flatMap(\.items)
        return bars.contains(where: holds) || corners.contains(where: holds) ? .bar : nil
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

    private func draftWidth(of side: BrowserLayoutPlan.Side, by translation: CGFloat, from width: CGFloat) {
        let edge = side.region.edge
        let revision = session.shown?.revision
        guard widthRevisions[edge] == nil || widthRevisions[edge] == revision else {
            widthDrafts[edge] = nil
            return
        }
        widthRevisions[edge] = revision
        let start = widthStarts[edge] ?? width
        widthStarts[edge] = start
        let moved = start + (side.edge == .leading ? translation : -translation)
        widthDrafts[edge] = min(
            CGFloat(LayoutEdge.wideMaximumWidth), max(CGFloat(LayoutEdge.railMinimumWidth), moved))
    }

    /// Settles a dragged side as a rail or a wide side, as a layout change
    /// Undo takes back. A wide sidebar keeps each window's own width, which
    /// its edge sets outside the editor, so a drag that leaves it wide snaps
    /// back to that width.
    private func commitWidth(of side: BrowserLayoutPlan.Side, isPrimary: Bool) {
        let edge = side.region.edge
        widthStarts[edge] = nil
        let began = widthRevisions.removeValue(forKey: edge)
        guard let draft = widthDrafts.removeValue(forKey: edge), began == session.shown?.revision else { return }
        let settled = BrowserLayoutEdit.settledWidth(Double(draft))
        let isWide = settled >= Double(LayoutEdge.wideMinimumWidth)
        guard isPrimary, isWide else {
            session.setWidth(of: edge, to: settled)
            return
        }
        if side.isRail { session.setWidth(of: edge, to: Double(LayoutEdge.standardSideWidth)) }
    }

    /// Lets go of a side's dragged width without settling it, when its handle
    /// goes before the drag ends.
    private func dropWidth(of edge: LayoutEdge) {
        widthStarts[edge] = nil
        widthRevisions[edge] = nil
        widthDrafts[edge] = nil
    }
}
