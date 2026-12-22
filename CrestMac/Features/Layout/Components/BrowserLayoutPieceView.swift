import SwiftUI

/// One piece of a customized layout: the room it takes where it stands,
/// sized on the grid, filled by the renderer of its role, which
/// ``BrowserLayoutComponentRegistry`` names. The renderer draws the piece's
/// content within the slot the piece gives it, so the piece tells no kind of
/// component from another.
struct BrowserLayoutPieceView: View {
    // MARK: - Variables

    let piece: LayoutPiece
    let form: BrowserLayoutPieceForm
    let context: BrowserLayoutPieceContext

    @Environment(\.browserSidebarWidgetRuntime) private var widgetRuntime
    @Environment(\.browserLayoutGrid) private var grid
    @Environment(\.browserLayoutSpansRows) private var spansRows

    private var model: BrowserRootModel { context.model }
    private var kind: LayoutPieceKind { piece.kind }

    // MARK: - Actions - Presentation

    var body: some View {
        // A widget across a bar or down a rail shows only while it has
        // something to show, and keeps no room while it hasn't.
        if !isAbsentWidget, pinReach != 0 {
            sized
        }
    }

    /// The piece as its role's renderer draws it, and in the editor as it
    /// stands in for what it shows.
    private var content: some View {
        BrowserLayoutComponentRegistry(slot: slot)
    }

    /// What the piece's renderer draws within: the piece, where it stands,
    /// and what its size here gives a control's plate and its pins' lines.
    private var slot: BrowserLayoutComponentSlot {
        BrowserLayoutComponentSlot(
            piece: piece, form: form, context: context, grid: grid, plate: plate, lines: lines, spansRows: spansRows)
    }

    /// Whether the piece is a widget across a bar or down a rail with
    /// nothing to show, outside the editor, which draws it always.
    private var isAbsentWidget: Bool {
        kind.isConditional && form != .column && !context.isInEditor
            && context.frontWidget(of: kind, in: widgetRuntime) == nil
    }

    // MARK: - Actions - Size

    /// The piece on the grid: a control in its cells, a piece sized in
    /// units across its row as wide as they reach, and down a rail, or a
    /// side in the editor, as tall as they reach, or shorter where its side
    /// runs short.
    private var sized: some View {
        let sizing = sizing
        let unitsWidth = sizing.unitsWidth.map { CGFloat($0) }
        let unitsHeight = sizing.unitsHeight.map { CGFloat($0) }
        return
            content
            .frame(
                width: unitsWidth == nil ? sizing.fixedWidth.map { CGFloat($0) } : nil,
                height: sizing.fixedHeight.map { CGFloat($0) }
            )
            .frame(
                minWidth: sizing.leastWidth.map { CGFloat($0) }, maxWidth: sizing.growsAcross ? .infinity : unitsWidth,
                minHeight: sizing.leastHeight.map { CGFloat($0) }, idealHeight: unitsHeight,
                maxHeight: sizing.growsDown ? .infinity : unitsHeight)
    }

    /// How the piece sizes where it draws, as its component sizes it in
    /// the core: the width and height it stands at, or those its units
    /// reach while there is room and the least it gives way to, and whether
    /// it takes what its row or its column leaves.
    private var sizing: LayoutPieceSizing {
        let facts = LayoutSizingFacts(
            form: form.layoutForm, isHeld: form.isHeld, grid: grid.facts,
            spansRows: spansRows, inEditor: context.isInEditor, pinReach: pinReach.map { Double($0) },
            heldWidth: Double(BrowserSiteControlMetrics.triggerSize.width),
            heldHeight: Double(BrowserSiteControlMetrics.triggerSize.height),
            spanningHeight: Double(BrowserLayoutPlan.spanningHeight),
            widgetsHeight: Double(BrowserLayoutPlan.widgetsHeight),
            tabRowPitch: Double(BrowserLayoutPlan.rowPitch(of: .openTabs) ?? 0),
            spaceCount: context.sidebar.availableSpaces.count)
        return (try? model.browser.core.query(MeasureSizing(piece: piece, facts: facts)))
            ?? LayoutPieceSizing(
                fixedWidth: nil, unitsWidth: nil, leastWidth: nil, growsAcross: false, growsDown: false,
                fixedHeight: nil, unitsHeight: nil, leastHeight: nil)
    }

    /// The plate a control's button fills: its columns across a row or a
    /// bar, a cell tall, and a cell down a rail.
    private var plate: CGSize {
        if form.isHeld { return BrowserSiteControlMetrics.triggerSize }
        return CGSize(
            width: sizing.fixedWidth.map { CGFloat($0) } ?? BrowserLayoutPlan.unit, height: BrowserLayoutPlan.unit)
    }

    /// How far the pinned tabs reach across a bar or a row, or down a rail:
    /// the shown Space's cells, and while a Space swipe moves, from the
    /// Space it leaves to the one it heads for along the swipe, so the room
    /// beside them gives and takes as it goes. None while there are none;
    /// nil for any other piece, or pins down a wide side.
    private var pinReach: CGFloat? {
        guard kind.role.standsAsPins, form != .column else { return nil }
        guard !context.isInEditor, let sample = model.layoutSwipe.sample,
            let leading = model.browser.spaceModel(sample.leadingID),
            let trailing = model.browser.spaceModel(sample.trailingID)
        else { return reach(ofPins: pinCells(in: model.browser.shownSpace)) }
        let start = reach(ofPins: pinCells(in: leading))
        let end = reach(ofPins: pinCells(in: trailing))
        return start == end ? start : sample.ease(start, end)
    }

    /// How far `cells` pins reach along their line, as the core measures
    /// them.
    private func reach(ofPins cells: Int) -> CGFloat {
        let reach = try? model.browser.core.query(
            MeasureReach(piece: piece, form: form.layoutForm, grid: grid.facts, lines: lines, cells: cells))
        return CGFloat(reach ?? 0)
    }

    /// How many cells the pinned tabs of `space` take across a bar or a
    /// row, or down a rail.
    private func pinCells(in space: SpaceModel?) -> Int {
        BrowserLayoutPinStrip.cells(
            pins: space?.shownPins.count ?? 0, form: form, grid: grid, holds: Int(piece.units) * lines,
            showsPlaces: context.isInEditor,
            isLocked: space.map { context.sidebar.spaceAccess.isLocked($0) } ?? false,
            carryingTab: space.map(model.sidebarInteraction.carriesTab(into:)) ?? false,
            aimingTab: space.map(model.sidebarInteraction.aimsTab(into:)) ?? false, lines: lines)
    }

    /// How many rows of cells the piece's pins stand in across a bar: both
    /// of a two-row bar's where it takes them, and one anywhere else.
    private var lines: Int {
        spansRows && form.isAcross ? LayoutEdge.maximumBarRows : 1
    }
}
