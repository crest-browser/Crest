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
        if let layout = session.shown {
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
                    let editor =
                        BrowserLayoutEditorSession.takesChanges(layout) ? editorContext(plan: plan, frame: frame) : nil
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
        .onExitCommand {
            if session.drag != nil { session.cancelDrag() } else { model.chrome.closeLayoutEditor() }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Customize Layout"))
    }

    private func canvas(plan: BrowserLayoutPlan, frame: BrowserLayoutEditorFrame, pieces: BrowserLayoutPieceContext)
        -> some View
    {
        ZStack(alignment: .topLeading) {
            pageCard(in: frame.page)
            if let side = plan.primary {
                sideRegion(side, in: frame.side(side.edge), pieces: pieces, isPrimary: true)
            }
            if let side = plan.secondary {
                sideRegion(side, in: frame.side(side.edge), pieces: pieces, isPrimary: false)
            }
            if pieces.editor != nil {
                ForEach([plan.primary, plan.secondary].compactMap(\.self), id: \.region.edge.tag) { side in
                    sideMenu(side, on: frame.page)
                }
            }
            if let bar = plan.top {
                barRegion(bar, in: frame.top, pieces: pieces)
            }
            if let bar = plan.bottom {
                barRegion(bar, in: frame.bottom, pieces: pieces)
            }
            ForEach(frame.closedEdges(of: plan), id: \.edge.tag) { zone in
                BrowserLayoutEditorDropZone(edge: zone.edge, isTargeted: session.drag?.target == .openEdge(zone.edge))
                    .frame(width: zone.rect.width, height: zone.rect.height)
                    .offset(x: zone.rect.minX, y: zone.rect.minY)
                    .opacity(session.drag == nil ? 0 : 1)
            }
            insertionIndicator(plan: plan, frame: frame)
            floatingPiece(pieces: pieces, in: frame.size)
        }
        .frame(width: frame.size.width, height: frame.size.height, alignment: .topLeading)
        .overlay(alignment: .bottom) {
            BrowserLayoutEditorBar(model: model, session: session)
                .padding(.bottom, frame.bottom.height + 20)
                .padding(.horizontal, 24)
                .frame(width: frame.page.width)
                .offset(x: frame.page.midX - frame.size.width / 2)
        }
        .animation(CrestMotion.collection.unlessReducingMotion(reduceMotion), value: session.shown)
        .animation(CrestMotion.hover.unlessReducingMotion(reduceMotion), value: session.drag?.target)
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
        .overlay { BrowserLayoutEditorRegionOutline() }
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

    /// A side's menu, on the page's corner beside the side, so a rail's
    /// pieces keep their room, and above the editor's bar, which a narrow
    /// page would otherwise lay over it.
    private func sideMenu(_ side: BrowserLayoutPlan.Side, on page: CGRect) -> some View {
        BrowserLayoutEditorRegionMenu(session: session, region: side.region)
            .padding(16)
            .padding(.bottom, BrowserLayoutEditorBar.height)
            .frame(
                width: page.width, height: page.height,
                alignment: side.edge == .leading ? .bottomLeading : .bottomTrailing
            )
            .offset(x: page.minX, y: page.minY)
    }

    private func barRegion(_ bar: BrowserLayoutPlan.Bar, in rect: CGRect, pieces: BrowserLayoutPieceContext)
        -> some View
    {
        BrowserLayoutBarView(bar: bar, context: pieces)
            .frame(width: rect.width, height: rect.height)
            .overlay { BrowserLayoutEditorRegionOutline() }
            .overlay(alignment: bar.region.edge == .top ? .bottomTrailing : .topTrailing) {
                if pieces.editor != nil {
                    BrowserLayoutEditorRegionMenu(session: session, region: bar.region)
                        .offset(y: bar.region.edge == .top ? 30 : -30)
                        .padding(.trailing, 12)
                }
            }
            .offset(x: rect.minX, y: rect.minY)
    }

    /// The page, resting behind the chrome while it is edited.
    private func pageCard(in rect: CGRect) -> some View {
        BrowserLayoutEditorPageCard(model: model, session: session)
            .padding(6)
            .frame(width: rect.width, height: rect.height)
            .offset(x: rect.minX, y: rect.minY)
            .allowsHitTesting(false)
    }

    // MARK: - Actions - Dragging

    private func editorContext(plan: BrowserLayoutPlan, frame: BrowserLayoutEditorFrame) -> BrowserLayoutEditorContext {
        BrowserLayoutEditorContext(session: session) { [session] point in
            BrowserLayoutEditorTargeting(plan: plan, frame: frame, frames: session.frames, dragged: session.drag?.piece)
                .target(at: point)
        }
    }

    @ViewBuilder private func insertionIndicator(plan: BrowserLayoutPlan, frame: BrowserLayoutEditorFrame) -> some View
    {
        if let drag = session.drag, let target = drag.target,
            let rect = BrowserLayoutEditorTargeting(
                plan: plan, frame: frame, frames: session.frames, dragged: drag.piece
            )
            .indicator(for: target)
        {
            Capsule()
                .fill(drag.problem == nil ? Color.accentColor : CrestColor.danger)
                .frame(width: rect.width, height: rect.height)
                .offset(x: rect.minX, y: rect.minY)
                .allowsHitTesting(false)
                .transition(.opacity)
        }
    }

    @ViewBuilder private func floatingPiece(pieces: BrowserLayoutPieceContext, in size: CGSize) -> some View {
        if let drag = session.drag {
            VStack(spacing: 6) {
                BrowserLayoutPieceView(piece: drag.piece, form: .bar, context: pieces.lifted)
                    .frame(height: BrowserLayoutPlan.rowHeight - 4)
                    .frame(maxWidth: 260)
                    .padding(6)
                    .background {
                        RoundedRectangle(cornerRadius: CrestRadius.compact + 4, style: .continuous)
                            .fill(CrestBrandTheme.flyout)
                            .shadow(color: .black.opacity(0.25), radius: 14, y: 6)
                    }
                    .overlay {
                        if drag.problem != nil {
                            RoundedRectangle(cornerRadius: CrestRadius.compact + 4, style: .continuous)
                                .strokeBorder(CrestColor.danger, lineWidth: 2)
                        }
                    }
                if let problem = drag.problem {
                    Text(problem.message)
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(CrestBrandTheme.flyout))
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
