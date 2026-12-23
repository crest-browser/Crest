import SwiftUI

/// Where the layout editor draws each piece of a layout and each row, in the
/// editor's coordinates, as the core stands them there.
@MainActor
struct BrowserLayoutEditorFrames {
    // MARK: - Types

    /// One piece where the editor draws it.
    struct Placement: Equatable {
        let piece: LayoutPiece
        /// How the core stands the piece.
        private let standing: StandingPiece
        /// How the piece stands there.
        let form: BrowserLayoutPieceForm
        let frame: CGRect
        /// The room the piece's row or column spans, which a piece that
        /// grows fills.
        let reach: CGRect

        /// Down a wide side, the side's columns, the first the piece stands
        /// over counting from zero.
        var grid: BrowserLayoutGrid? { form == .column ? BrowserLayoutGrid(standing.grid) : nil }
        /// Across a bar or a row, the columns it stands on, which what the
        /// piece draws stands on too; nil anywhere else.
        var line: BrowserLayoutGrid? { form.isAcross ? BrowserLayoutGrid(standing.grid) : nil }
        var firstColumn: Int { standing.firstColumn }
        /// How many of the side's columns the piece stands over.
        var columnCount: Int { standing.columns }
        /// How many rows of a bar the piece's cells stand in: both where it
        /// takes them.
        var lines: Int { standing.lines }
        /// Whether the piece stands in one of a bar's two rows.
        var sharesBar: Bool { standing.sharesBar }
        /// How the piece sizes there: the units it may take, the steps its
        /// grabber snaps to, the columns it may take across a wide side, and
        /// the pins it holds.
        private var resizing: LayoutResizing { standing.resizing }

        /// The band the piece stands in, whose depth the editor, where no
        /// button takes a press, has no use for.
        var band: BrowserLayoutBand { BrowserLayoutBand(depth: 0, sharesBar: sharesBar) }

        /// The buttons of a group, each where the group draws it; none for
        /// any other piece.
        var buttons: [(button: LayoutPiece, frame: CGRect)] {
            piece.buttons.compactMap { button in
                standing.buttons.first { $0.cellID == button.id }.map { (button, $0.frame.rect) }
            }
        }

        init(_ piece: LayoutPiece, standing: StandingPiece) {
            self.piece = piece
            self.standing = standing
            form =
                standing.form.isRail ? .rail : !standing.form.isAcross ? .column : standing.inSide ? .row : .bar
            frame = standing.frame.rect
            reach = standing.reach.rect
        }

        /// The units the piece may take where it stands, along its row, down
        /// a rail, or down a wide side for a piece that may grow there, and
        /// whether it may grow; nil where it draws its own height.
        var span: LayoutSpan? { resizing.span }

        /// Down a wide side, the columns the piece may take across it; nil
        /// where it takes no other width.
        var columns: ClosedRange<Int>? {
            guard let least = resizing.leastColumns, let most = resizing.mostColumns else { return nil }
            return least...most
        }

        /// Down a wide side, the columns the piece's leading edge may stand
        /// at, its trailing edge kept; nil where that edge doesn't move.
        var leadingColumns: ClosedRange<Int>? {
            guard let earliest = resizing.earliestColumn, let latest = resizing.latestColumn else { return nil }
            return earliest...latest
        }

        /// How many pins the piece holds at its size, where it holds the
        /// pinned tabs.
        var pinsHeld: Int? { resizing.pinsHeld }

        /// Whether the piece's edge follows its grabber while it is sized,
        /// each row it crosses showing as far as the edge has reached,
        /// rather than standing at each size it snaps to.
        var followsGrabber: Bool { resizing.followsGrabber }

        /// The piece turned to grow or not. One that stops growing keeps
        /// the size it stands at, in whole units its kind may take, so
        /// nothing round it moves.
        func growing(_ grows: Bool) -> LayoutPiece {
            guard !grows, piece.grows, let span else { return piece.sized(grows: grows) }
            let held = Int(units(in: form.isAcross ? frame.width : frame.height).rounded(.down))
            return piece.sized(units: min(max(held, span.minimum), span.maximum), grows: false)
        }

        /// How long the piece stands along its run at `units`.
        func length(of units: Int) -> CGFloat {
            CGFloat(resizing.margin + Double(units) * resizing.pitch - resizing.gap)
        }

        /// How many units, a part of one included, a run `length` long
        /// holds.
        func units(in length: CGFloat) -> CGFloat {
            (length - CGFloat(resizing.margin) + CGFloat(resizing.gap)) / CGFloat(resizing.pitch)
        }

        /// How many units the piece stands at along its run: its size, or
        /// more where the pins it holds take more, and no more than a Space
        /// has pins for, which its size may ask once its rows hold more.
        var standingUnits: Int {
            let stands = max(Int(piece.units), Int(units(in: form.isAcross ? frame.width : frame.height).rounded()))
            return min(stands, max(Int(span?.maximum ?? .max), 1))
        }

        /// Whether the piece holds the Space's pins, which may stand it
        /// larger than its size.
        var holdsPins: Bool {
            piece.kind.role.holdsPins
        }
    }

    /// A piece whose edge follows its grabber while it is sized: it stands
    /// `length` long down its side, whatever its units hold.
    struct Stretch: Equatable {
        let id: UUID
        let length: CGFloat
    }

    // MARK: - Variables

    /// Every piece in sight, in the order the editor draws them.
    let placements: [Placement]
    let pieces: [UUID: CGRect]
    let rows: [UUID: CGRect]
    /// Where the piece being carried would land: its own place, or the room
    /// its buttons take in the group they went in with. Nil where nothing is
    /// carried or an address field takes it.
    let landing: CGRect?
    /// The grip that moves each group whole, where the canvas has room for
    /// one.
    private let grips: [StandingGrip]
    /// What the core stands them by, or nil before the editor draws.
    private let facts: BrowserLayoutEditorFacts?

    // MARK: - Initializers

    /// The frames of an editor that has drawn nothing yet.
    init() {
        placements = []
        pieces = [:]
        rows = [:]
        landing = nil
        grips = []
        facts = nil
    }

    /// Where the editor draws `layout`, as `standing` says the core stands it
    /// by `facts`.
    init(of layout: DeviceLayout, standing: StandingLayout?, facts: BrowserLayoutEditorFacts) {
        let items = layout.regions.flatMap(\.items) + layout.corners.flatMap(\.items)
        let byID = Dictionary(
            items.flatMap(BrowserLayoutPlan.pieces).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        placements = (standing?.pieces ?? []).filter { !$0.isFolded }.compactMap { standing in
            byID[standing.id].map { Placement($0, standing: standing) }
        }
        pieces = Dictionary(placements.map { ($0.piece.id, $0.frame) }, uniquingKeysWith: { first, _ in first })
        rows = Dictionary(
            (standing?.rows ?? []).map { ($0.id, $0.frame.rect) }, uniquingKeysWith: { first, _ in first })
        landing = standing?.landing?.rect
        grips = standing?.grips ?? []
        self.facts = facts
    }

    // MARK: - Actions - Reading

    /// The frame of a side's top-level item: its row's or its piece's.
    func item(_ item: LayoutItem) -> CGRect? {
        if let row = BrowserLayoutPlan.row(item) { return rows[row.id] }
        return BrowserLayoutPlan.piece(item).flatMap { pieces[$0.id] }
    }

    /// The piece drawn at `point`, the smallest where two meet.
    func placement(at point: CGPoint) -> Placement? {
        placements.filter { $0.frame.contains(point) }.min { $0.frame.width < $1.frame.width }
    }

    func placement(of id: UUID) -> Placement? {
        placements.first { $0.piece.id == id }
    }

    // MARK: - Actions - Held Buttons

    /// The buttons the address field drawn at `field` holds, as `plan`
    /// names them, each where the field draws it; none where the field is a
    /// rail's button, or its row leaves it only its symbol.
    func heldButtons(of field: Placement, in plan: BrowserLayoutPlan) -> [(held: LayoutHeldButton, frame: CGRect)] {
        guard field.piece.kind.holdsButtons, !field.form.isRail,
            !field.form.isAcross || field.frame.width >= BrowserLayoutPlan.leastWidth(of: field.piece.kind) - 0.5
        else { return [] }
        let held = plan.heldButtons(of: field.piece)
        let buttons = BrowserAddressHeldButtons(
            leading: held.filter(\.leads).map { BrowserAddressHeldButtons.Button(held: $0, showsOnHover: false) },
            trailing: held.filter { !$0.leads }.map { BrowserAddressHeldButtons.Button(held: $0, showsOnHover: false) })
        let frames = buttons.keptFrames(in: field.frame, metrics: .pointer)
        return held.compactMap { button in frames[button.id].map { (button, $0) } }
    }

    /// The button an address field drawn here holds at `point`, as `plan`
    /// names the field's buttons, and the field.
    func heldButton(at point: CGPoint, in plan: BrowserLayoutPlan) -> (field: Placement, held: LayoutHeldButton)? {
        guard let field = placement(at: point),
            let button = heldButtons(of: field, in: plan).first(where: { $0.frame.contains(point) })
        else { return nil }
        return (field, button.held)
    }

    // MARK: - Actions - Groups

    /// The buttons of the group `piece` drawn away from the layout at `frame`,
    /// as it would stand in `form` across `lines` of a bar's rows, one of two
    /// where it `sharesBar`; none for any other piece.
    func buttons(
        of piece: LayoutPiece, form: BrowserLayoutPieceForm, in frame: CGRect, lines: Int, sharesBar: Bool
    ) -> [(button: LayoutPiece, frame: CGRect)] {
        guard let facts, piece.isGroup, !piece.buttons.isEmpty, let columns = piece.controlColumns else { return [] }
        let sizing = sizingFacts(
            form: form, grid: BrowserLayoutGrid(piece: frame.width, across: columns), spansRows: lines > 1,
            sharesBar: sharesBar, drawing: facts.window.drawing)
        let places = try? facts.core.query(PlaceActions(piece: piece, facts: sizing, hidden: [], band: 0))
        return piece.buttons.compactMap { button in
            places?.places.first { $0.cellID == button.id }
                .map { (button, $0.frame.rect.offsetBy(dx: frame.minX, dy: frame.minY)) }
        }
    }

    /// Where `carried`, a button or a group of them, goes in with the button
    /// or the group `stood`, with the pointer at `point`, as the core aims it
    /// over `frame`, where that draws, having last aimed at `last`. Nil where
    /// it goes beside them, or either is no button.
    func groupTarget(
        for carried: LayoutPiece, in stood: Placement, drawnAt frame: CGRect, at point: CGPoint,
        after last: LayoutTarget?
    ) -> LayoutTarget? {
        facts.flatMap {
            LayoutTarget.group(
                with: stood.piece, for: carried, form: stood.form, sharesBar: stood.sharesBar && stood.lines < 2,
                drawnAt: frame, at: point, after: last, asking: $0.core)
        }
    }

    /// Where the grip that moves `group` whole draws, where a press takes it,
    /// and the way there, which keeps the grip on show while the pointer
    /// crosses it; nil where the canvas has no room for it.
    func moveGrip(of group: Placement) -> (frame: CGRect, hitRect: CGRect, way: CGRect)? {
        grips.first { $0.pieceID == group.piece.id }.map { ($0.frame.rect, $0.hitFrame.rect, $0.way.rect) }
    }

    /// Where a group drawn here draws the button `id`, or nil where none
    /// holds it.
    func button(_ id: UUID) -> CGRect? {
        placements.lazy.flatMap(\.buttons).first { $0.button.id == id }?.frame
    }

    /// The button of `group` drawn next to its button `id` across it where
    /// `isAcross`, or down it, toward its start when `backwards`; nil at its
    /// end that way.
    func button(beside id: UUID, in group: Placement, backwards: Bool, isAcross: Bool) -> UUID? {
        let buttons = group.buttons
        guard let stood = buttons.first(where: { $0.button.id == id })?.frame else { return nil }
        let beside = buttons.compactMap { button, frame -> (id: UUID, distance: CGFloat)? in
            let (first, last) = backwards ? (frame, stood) : (stood, frame)
            let gap = isAcross ? last.minX - first.maxX : last.minY - first.maxY
            // Less than none where one stands level with the other.
            guard button.id != id, gap > -0.5 else { return nil }
            return (button.id, gap + abs(isAcross ? frame.midY - stood.midY : frame.midX - stood.midX))
        }
        return beside.min { $0.distance < $1.distance }?.id
    }

    /// How tall `piece` rests across a bar, where it stands in none: as the
    /// core stands a group's buttons together, and a cell for any other.
    func restingHeight(of piece: LayoutPiece) -> CGFloat {
        guard piece.isGroup, let facts else { return BrowserLayoutPlan.unit }
        let sizing = sizingFacts(
            form: .bar, grid: .standard, spansRows: false, sharesBar: false, drawing: facts.window.drawing)
        let height = try? facts.core.query(MeasureSizing(piece: piece, facts: sizing)).fixedHeight
        return height.map { CGFloat($0) } ?? BrowserLayoutPlan.unit
    }

    private func sizingFacts(
        form: BrowserLayoutPieceForm, grid: BrowserLayoutGrid, spansRows: Bool, sharesBar: Bool,
        drawing: LayoutDrawingFacts
    ) -> LayoutSizingFacts {
        LayoutSizingFacts(
            form: form.layoutForm, isHeld: false, grid: grid.facts, spansRows: spansRows, sharesBar: sharesBar,
            inSide: form.isInSide, inEditor: true, pinReach: nil, drawing: drawing)
    }
}
