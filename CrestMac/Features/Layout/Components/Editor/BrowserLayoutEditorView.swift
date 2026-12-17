import SwiftUI

/// What an editable piece needs from the editor: the session it edits, and
/// where a piece dragged to a point would land.
struct BrowserLayoutEditorContext {
    // MARK: - Variables

    let session: BrowserLayoutEditorSession
    let target: @MainActor (CGPoint) -> BrowserLayoutEditorSession.Target?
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
    /// How far the floating piece's center stays from the window's edges.
    private static let floatingInset = CGSize(width: 140, height: 32)
    /// The narrowest and widest a floating piece wider than a button draws.
    private static let floatingWidths: ClosedRange<CGFloat> = 160...240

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
                ForEach(frame.handledCorners, id: \.tag) { corner in
                    cornerHandle(corner, frame: frame)
                }
            }
            floatingPiece(pieces: pieces, in: frame.size)
        }
        .frame(width: frame.size.width, height: frame.size.height, alignment: .topLeading)
        // Everything here stands on the Space's colours, so it wears the
        // Space's ink, as the sidebar does.
        .modifier(SpacePagerColorScheme(spaces: pieces.sidebar.availableSpaces, shown: model.browser.shownSpace))
        .animation(CrestMotion.collection.unlessReducingMotion(reduceMotion), value: session.rendered)
        .animation(CrestMotion.hover.unlessReducingMotion(reduceMotion), value: session.drag?.target)
    }

    /// A soft wash over the region the dragged piece would land in.
    @ViewBuilder private func landingWash(_ edge: LayoutEdge) -> some View {
        if let target = session.drag?.target, target.edge == edge, session.drag?.problem == nil {
            RoundedRectangle(cornerRadius: CrestRadius.control, style: .continuous)
                .fill(CrestColor.hover)
                .padding(4)
                .allowsHitTesting(false)
                .transition(.opacity)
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
        .overlay { landingWash(side.region.edge) }
        .overlay(alignment: side.edge == .leading ? .bottomTrailing : .bottomLeading) {
            if pieces.editor != nil {
                // Clear of the handle of the corner below it.
                BrowserLayoutEditorRegionMenu(session: session, region: side.region)
                    .offset(x: side.edge == .leading ? 30 : -30, y: -40)
            }
        }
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
            .overlay { landingWash(bar.region.edge) }
            .overlay(alignment: bar.region.edge == .top ? .bottomTrailing : .topTrailing) {
                if pieces.editor != nil {
                    BrowserLayoutEditorRegionMenu(session: session, region: bar.region)
                        .offset(y: bar.region.edge == .top ? 20 : -20)
                        .padding(.trailing, 10)
                }
            }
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
                Self.cornerShape
                    .strokeBorder(CrestBrandTheme.line, lineWidth: CrestLayout.hairline)
                    .padding(Self.cornerInset)
                    .allowsHitTesting(false)
            }
            .overlay {
                if case .corner(corner.corner, _) = session.drag?.target, session.drag?.problem == nil {
                    Self.cornerShape
                        .fill(CrestColor.hover)
                        .padding(Self.cornerInset)
                        .allowsHitTesting(false)
                        .transition(.opacity)
                }
            }
            .offset(x: rect.minX, y: rect.minY)
    }

    private static let cornerShape = RoundedRectangle(cornerRadius: CrestRadius.control, style: .continuous)
    private static let cornerInset: CGFloat = 3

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
        BrowserLayoutEditorContext(session: session) { [session] point in
            guard let base = session.shown else { return nil }
            return BrowserLayoutEditorTargeting(
                plan: plan, base: base, frame: frame, frames: session.frames, dragged: session.drag?.piece,
                current: session.drag?.target
            )
            .target(at: point)
        }
    }

    private var floatingShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: CrestRadius.compact + 4, style: .continuous)
    }

    @ViewBuilder private func floatingPiece(pieces: BrowserLayoutPieceContext, in size: CGSize) -> some View {
        if let drag = session.drag {
            VStack(spacing: 6) {
                BrowserLayoutPieceView(piece: floating(drag.piece), form: .bar, context: pieces.lifted)
                    .frame(width: floatingWidth(of: drag.piece), height: BrowserLayoutPlan.rowHeight - 4)
                    .padding(6)
                    .background {
                        CrestSurfaceLayer(shape: floatingShape)
                            .overlay {
                                floatingShape.strokeBorder(
                                    drag.problem == nil ? CrestColor.subtleBorder : CrestColor.danger,
                                    lineWidth: drag.problem == nil ? 0.5 : 1.5)
                            }
                    }
                    .crestElevation(.dragged)
                if let problem = drag.problem, drag.target != nil {
                    Text(problem.message)
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background { CrestSurfaceLayer(shape: Capsule()) }
                        .crestElevation(.control)
                }
            }
            .fixedSize()
            .scaleEffect(1.04)
            .position(
                // Kept whole inside the window, even with the pointer at its edge.
                x: min(max(drag.location.x, Self.floatingInset.width), size.width - Self.floatingInset.width),
                y: min(max(drag.location.y, Self.floatingInset.height), size.height - Self.floatingInset.height)
            )
            .allowsHitTesting(false)
        }
    }

    /// The dragged piece as it floats: filling its card, whatever size it
    /// had where it stood.
    private func floating(_ piece: LayoutPiece) -> LayoutPiece {
        LayoutPiece(id: piece.id, kind: piece.kind, units: piece.kind.bar?.standard ?? piece.units, grows: true)
    }

    /// How wide the floating piece draws: a button as it is, anything wider
    /// about as wide as it stood, so a field reads as a field.
    private func floatingWidth(of piece: LayoutPiece) -> CGFloat? {
        guard piece.kind.controlWidth == nil else { return nil }
        let stood = session.frames.pieces[piece.id]?.width ?? Self.floatingWidths.upperBound
        return min(max(stood, Self.floatingWidths.lowerBound), Self.floatingWidths.upperBound)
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
