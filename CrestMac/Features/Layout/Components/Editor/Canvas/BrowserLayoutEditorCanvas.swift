import AppKit
import SwiftUI

/// The regions and pieces of the layout editor, drawn and moved by AppKit:
/// each region a section, each piece a cell on the grid, and the piece being
/// carried floating over them where it would land.
///
/// The canvas lays every piece out itself, for the window's layout and for
/// each draft of it while a piece is carried or sized, and moves them on Core
/// Animation. Carrying a piece follows the pointer at the display's full rate,
/// the pieces making room for it glide on the render server, and SwiftUI lays
/// nothing out until the piece is put down. It
/// takes every press over a piece itself, so a piece answers the pointer as
/// one, and lets every other press through to the editor beneath it.
@MainActor
final class BrowserLayoutEditorCanvas: NSView, NSViewToolTipOwner {
    // MARK: - Types

    typealias PieceCell = BrowserLayoutEditorCell<BrowserLayoutEditorPieceContent>
    typealias SectionCell = BrowserLayoutEditorCell<Color>
    typealias Placement = BrowserLayoutEditorFrames.Placement
    /// Where a layout stands in the editor, a piece whose edge follows its
    /// grabber standing as long as it reaches.
    typealias Measuring = @MainActor (DeviceLayout, BrowserLayoutEditorFrames.Stretch?) -> Measure

    /// Where a layout stands in the editor: its plan, its regions and its
    /// pieces.
    struct Measure {
        let plan: BrowserLayoutPlan
        let frame: BrowserLayoutEditorFrame
        let frames: BrowserLayoutEditorFrames
    }

    /// What the canvas draws.
    struct Scene {
        /// Where a layout stands in the editor at the window's size and its
        /// sides' widths, which the canvas asks of each layout it draws.
        let measure: Measuring
        let selection: UUID?
        let takesChanges: Bool
        /// How each component stands down a sidebar, which a piece carried
        /// there or nowhere shows.
        let samples: BrowserLayoutComponentSamples
        let reduceMotion: Bool
        /// The way the window reads.
        let direction: LayoutDirection
        /// Whether a bar's or a side's edge follows the pointer, which the
        /// canvas follows at once; let go, the region glides to the rows or
        /// the width it keeps.
        var followsEdge = false
    }

    /// The stacking of the canvas's layers: the regions' sections, the cards
    /// widgets share, the pieces, the piece carried, then its badge, grabbers
    /// and caption. Set once per view, so nothing is moved between
    /// superviews while a piece is carried.
    enum Depth {
        static let section: CGFloat = -2
        static let piece: CGFloat = 0
        /// The selected piece, whose ring reaches past it over its
        /// neighbours.
        static let selected: CGFloat = 1
        static let landing: CGFloat = 5
        static let carried: CGFloat = 10
        static let chrome: CGFloat = 20
    }

    /// What draws each cell's content.
    struct Painter {
        /// Draws what a cell draws where a plan places its piece.
        typealias Piece = (Drawing, BrowserLayoutPlan) -> BrowserLayoutEditorPieceContent

        /// A piece as it stands in a form where a plan places it.
        let piece: Piece
        let badge: () -> BrowserLayoutEditorRemoveBadge
        let caption: (LocalizedStringResource?) -> BrowserLayoutEditorProblemCaption
        /// Whether the canvas draws in a dark scheme.
        let isDark: Bool
        /// The Space's ink, which rings the selected piece.
        let ink: Color
    }

    /// What a piece's cell draws: the piece in its form, on the columns of
    /// the row it stands across.
    struct Drawing: Equatable {
        let piece: LayoutPiece
        let form: BrowserLayoutPieceForm
        let line: BrowserLayoutGrid?
        /// How many of a bar's rows it stands across, and the band it stands
        /// in.
        let lines: Int
        let band: BrowserLayoutBand
        /// The size the piece lays itself out at, scaled down to fit the
        /// cell, or nil for the cell's own.
        let laidOut: CGSize?
        let followsPinnedTabs: Bool
        /// Whether the open tabs stand under the Space's title, which another
        /// piece naming the Space may hide.
        let showsSpaceTitle: Bool
        /// The buttons carried out of or into a field or a group, which it
        /// leaves a gap for.
        let carried: Set<UUID>
    }

    /// A press on a piece, before it moves far enough to pick the piece up.
    private struct Press {
        /// The piece a click picks: the field, for a press on a button it
        /// holds.
        let id: UUID
        let point: CGPoint
        /// The button an address field holds under the press, or one of the
        /// picked group's, which a drag lifts out rather than the piece.
        var held: LayoutPiece?
        /// The button of a group under the press, which a click picks in the
        /// group's settings.
        var button: UUID?
    }

    // MARK: - Static Variables

    /// The widest and the tallest a carried piece draws under the pointer,
    /// small enough to aim between the pieces it passes whatever the size of
    /// the place it would land, which the pieces there open at full size
    /// and outline.
    private static let floatingWidest: CGFloat = 220
    private static let floatingTallest = BrowserLayoutPlan.unit * 4
    /// How thick the outline of where a carried piece would land draws.
    private static let landingBorder: CGFloat = 1.5
    /// How far a press moves before it picks its piece up.
    private static let liftDistance: CGFloat = 3
    /// The room between a piece and its size chip.
    static let chipGap: CGFloat = 8
    /// How far past its piece's corner the remove badge reaches.
    static let badgeReach: CGFloat = 11
    /// The room between the remove badge and the grabber below it.
    static let handleClearance: CGFloat = 2
    /// How far a grabber's drawing reaches past its line, for its shadow.
    static let gripOutset: CGFloat = 6
    /// How faint the selected piece's other grabbers draw while one is held.
    static let restingGripOpacity: CGFloat = 0.35
    /// The narrowest flexible space that shows a plate; narrower, it is the
    /// gap it keeps.
    private static let flexiblePlateWidth: CGFloat = 24
    /// The caption's height under the carried piece.
    private static let captionHeight: CGFloat = 26
    /// How far a piece's edge gives past its least before it stops, which
    /// it springs back from on release.
    static let limitGive: CGFloat = 4

    // MARK: - Variables

    let session: BrowserLayoutEditorSession
    var scene: Scene?
    var painter: Painter?
    /// Where the layout the canvas draws stands: the window's, or the one a
    /// piece is carried or sized in.
    var measure: Measure?
    /// The layout `measure` places.
    private var measured: DeviceLayout?
    /// How deep the bars stood when the canvas last drew them.
    private var drawnBars: (top: CGFloat, bottom: CGFloat)?
    /// How wide the sides laid their pieces out when the canvas last drew
    /// them, and whether an edge followed the pointer.
    private var drawnContent: (left: CGFloat, right: CGFloat)?
    private var drewFollowing = false
    var cells: [UUID: PieceCell] = [:]
    /// What each cell draws, so a cell redraws only when that changes:
    /// the piece, its form, and for the Space's open tabs down a side,
    /// whether its pinned tabs and its title stand above them.
    private var drawn: [UUID: Drawing] = [:]
    /// Each region's section, by its edge or corner.
    private var sections: [String: SectionCell] = [:]
    var badge: NSHostingView<BrowserLayoutEditorRemoveBadge>?
    private var caption: NSHostingView<BrowserLayoutEditorProblemCaption>?
    /// The outline of where the carried piece would land.
    private var landing: SectionCell?
    /// The grabbers on the selected piece's edges and corner that move.
    var grips: [BrowserLayoutEditorGrip: NSHostingView<BrowserLayoutEditorGripMark>] = [:]
    /// The grabber under the pointer.
    var hoveredGrip: BrowserLayoutEditorGrip?
    var chip: NSHostingView<BrowserLayoutEditorSizeChip>?
    /// Where Grow stands in the chip.
    var growFrame: CGRect?
    var isGrowHovered = false
    /// The piece carried, or settling where it was put down.
    var floating: UUID?
    /// The group the carried piece would join, or the button it would make one
    /// with, which the piece stands clear of while the pointer is over it.
    private var joining: CGRect?
    var hovered: UUID?
    private var press: Press?
    /// The piece whose size a grabber is dragging, and that grabber.
    var resizing: Placement?
    var resizingGrip = BrowserLayoutEditorGrip.run
    /// How far past the end of its run the grabber was pressed, which it
    /// keeps from the pointer as it is dragged.
    var gripOffset: CGFloat = 0
    /// The size the grabber last snapped to, so each snap ticks once: the
    /// size a piece whose edge follows the grabber keeps if let go.
    var snapped: LayoutPiece?
    /// How long the piece being sized stands while its edge follows the
    /// grabber, and how long it stood when the canvas last drew it.
    var stretch: BrowserLayoutEditorFrames.Stretch?
    var drawnStretch: BrowserLayoutEditorFrames.Stretch?
    /// Whether the grabber held is dragged past where the piece stops.
    var isAtLimit = false
    /// The line between the selected piece and the piece it grows beside,
    /// the one being dragged, the share it last snapped to, and the chip
    /// that reads it.
    var shareMark: NSView?
    var sharing: BrowserLayoutEditorShareLine?
    var snappedShare: LayoutShare?
    var shareChip: NSHostingView<BrowserLayoutEditorShareChip>?
    var isShareHovered = false
    /// The scheme the cells last drew in, so a change of it redraws them.
    private var drawnDark: Bool?
    private lazy var tracking = NSTrackingArea(
        rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self)

    override var isFlipped: Bool { true }

    /// Which way a layer's y runs against the canvas's own.
    private var layerDirection: CGFloat {
        convertToLayer(NSPoint(x: 0, y: 1)).y - convertToLayer(.zero).y
    }

    private var step: TimeInterval {
        BrowserStagePiece.frameStep(on: window?.screen)
    }

    // MARK: - Initializers

    init(session: BrowserLayoutEditorSession) {
        self.session = session
        super.init(frame: .zero)
        wantsLayer = true
        addTrackingArea(tracking)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    isolated deinit {
        session.follower = nil
        session.drafter = nil
        session.shaker = nil
        session.gripReleaser = nil
    }

    // MARK: - Actions - Updating

    /// Draws `scene`, as SwiftUI gives it: once the editor opens, and again
    /// only when the window's layout, its size or a side's width changes,
    /// never while a piece is carried.
    func update(_ scene: Scene, painter: Painter) {
        self.scene = scene
        self.painter = painter
        appearance = NSAppearance(named: painter.isDark ? .darkAqua : .aqua)
        session.follower = { [weak self] point in self?.follow(point) }
        session.drafter = { [weak self] in self?.redraft() }
        session.shaker = { [weak self] ids in self?.shake(ids) }
        session.gripReleaser = { [weak self] in self?.releaseGrip() ?? false }
        let redraws = drawnDark != painter.isDark
        drawnDark = painter.isDark
        place(redraws: redraws)
        // The selected piece names itself in the settings column, and its
        // chip stands by it, which a tooltip would cover.
        removeAllToolTips()
        for placement in measure?.frames.placements ?? [] where placement.piece.id != scene.selection {
            addToolTip(drawn(placement.frame), owner: self, userData: nil)
        }
    }

    /// Shakes the pieces with `ids` where they show, as a drag meets what
    /// they keep, or only what they draw where `contents`. Reduce Motion
    /// keeps them still; the session's haptic says it.
    func shake(_ ids: [UUID], contents: Bool = false) {
        guard scene?.reduceMotion == false else { return }
        for id in ids { cells[id]?.shake(contents: contents) }
    }

    /// Draws the layout as the session drafts it now: the carried piece where
    /// it would land, or the sized piece at its size, its neighbours parting
    /// for it on the render server. Nothing here asks SwiftUI to lay out.
    private func redraft() {
        place(redraws: false)
    }

    /// Lays the session's layout out and moves every cell to where it now
    /// stands: gliding when the layout changed, standing at once when only
    /// the window or a side's width did.
    func place(redraws: Bool) {
        guard let scene, let painter, let layout = session.rendered else { return }
        let measure = scene.measure(layout, stretch)
        let bars = (top: measure.frame.topHeight, bottom: measure.frame.bottomHeight)
        let content = (left: measure.frame.leftContent, right: measure.frame.rightContent)
        // Let go, a region or a piece whose edge followed the pointer glides
        // to the size it keeps; while a side's edge follows it, its pieces
        // glide to each count of columns it comes to.
        let settles =
            (!scene.followsEdge && (drewFollowing || drawnBars.map { $0 != bars } ?? false))
            || (scene.followsEdge && drawnContent.map { $0 != content } ?? false)
            || (drawnStretch != nil && stretch == nil)
        let moves = (measured.map { $0 != layout } ?? false) || settles
        drawnBars = bars
        drawnContent = content
        drewFollowing = scene.followsEdge
        drawnStretch = stretch
        self.measure = measure
        measured = layout
        session.frames = measure.frames
        session.drawn = (measure.plan, measure.frame)
        let isEditing = session.drag != nil || session.sizing != nil
        let spring: Spring? =
            scene.reduceMotion || !moves
            ? nil : isEditing ? CrestMotion.dragReorderSpring : CrestMotion.collectionSpring
        placeSections(measure, along: spring)
        // A piece being sized draws again at each size it snaps to, as the
        // window would; only a carried piece's neighbours keep what they draw.
        placePieces(
            measure, scene: scene, painter: painter, redraws: redraws, holds: session.drag != nil, along: spring)
        placeFloating(measure, scene: scene, painter: painter)
        refreshHover()
        // The selected piece's grabbers and chip stand by it, wherever the
        // pointer is.
        placeGrips()
        placeChip()
        window?.invalidateCursorRects(for: self)
    }

    /// Each open region's section: a soft wash the region's plates rest on,
    /// deeper where the carried piece would land.
    private func placeSections(_ measure: Measure, along spring: Spring?) {
        var shown = Set<String>()
        let target = session.drag.flatMap { $0.problem == nil ? $0.target : nil }
        for (id, rect, isTargeted) in Self.sections(of: measure, target: target) {
            let frame = drawn(rect.shrunk(by: Self.sectionInset))
            // A side dragged closed leaves its section no room, and the
            // section goes with it.
            guard !frame.isEmpty else { continue }
            shown.insert(id)
            let fill = color(isTargeted ? CrestColor.hover : .primary.opacity(CrestOpacity.dropSlot))
            if let section = sections[id] {
                section.lie(at: frame, along: spring, step: step)
                section.tint(fill, animated: true)
                continue
            }
            let section = SectionCell(content: Color.clear)
            section.direction = layerDirection
            section.round(Self.sectionRadius)
            section.frame = frame
            section.layer?.zPosition = Depth.section
            section.tint(fill, animated: false)
            addSubview(section)
            sections[id] = section
            if spring != nil { section.enter(step: step, reducesMotion: false) }
        }
        for (id, section) in sections where !shown.contains(id) {
            section.leave(step: step)
            sections[id] = nil
        }
    }

    /// How far a piece's plate stands in from its cell, so two cells a
    /// gutter apart read as two plates.
    static let plateInset: CGFloat = 1
    /// How far a region's section stands in from the region's edges, so two
    /// side by side stand apart.
    private static let sectionInset: CGFloat = 2
    /// The section's corners, a card's, round the plates inside it.
    private static var sectionRadius: CGFloat { CrestRadius.card }

    /// The open regions of `measure`, by a name that stays while each stays
    /// open, and whether the carried piece would land in each.
    private static func sections(of measure: Measure, target: BrowserLayoutEditorSession.Target?)
        -> [(String, CGRect, Bool)]
    {
        let plan = measure.plan
        let frame = measure.frame
        var sections: [(String, CGRect, Bool)] = []
        for side in [plan.primary, plan.secondary].compactMap({ $0 }) {
            let edge = side.region.edge
            sections.append(("\(edge.tag)", frame.side(side.edge), target?.edge == edge))
        }
        for bar in [plan.top, plan.bottom].compactMap({ $0 }) {
            let edge = bar.region.edge
            sections.append(("\(edge.tag)", frame.rect(of: edge), target?.edge == edge))
        }
        for corner in plan.ownCorners where plan.bar(along: corner.corner.bar) != nil {
            let isTargeted: Bool
            isTargeted = target?.corner == corner.corner
            sections.append(("corner-\(corner.corner.tag)", frame.rect(of: corner.corner), isTargeted))
        }
        return sections
    }

    private func placePieces(
        _ measure: Measure, scene: Scene, painter: Painter, redraws: Bool, holds: Bool, along spring: Spring?
    ) {
        let carried = session.drag?.piece.id
        // A preset, or the default layout, gives every piece a new identity:
        // a piece the layout holds once keeps its cell, which
        // glides to where it now stands, rather than fading out while a
        // twin fades in.
        let placed = Set(measure.frames.placements.map(\.piece.id))
        var spare = Self.spares(
            in: cells.keys.filter { !placed.contains($0) && $0 != carried && $0 != floating },
            parts: drawn.mapValues(\.piece.part))
        for placement in measure.frames.placements where cells[placement.piece.id] == nil {
            guard let old = spare.removeValue(forKey: placement.piece.part) else { continue }
            cells[placement.piece.id] = cells.removeValue(forKey: old)
            drawn[placement.piece.id] = drawn.removeValue(forKey: old)
        }
        var shown = Set<UUID>()
        for placement in measure.frames.placements {
            let id = placement.piece.id
            shown.insert(id)
            let cell = cell(
                for: placement.piece, form: placement.form, line: placement.line, lines: placement.lines,
                band: placement.band, in: measure.plan, painter: painter, redraws: redraws)
            // While a piece is carried or sized, what each piece draws keeps
            // its size, so nothing in it is laid out again as it moves; one
            // whose edge follows its grabber lays out every row it shows,
            // the edge covering those past it. A group lays its buttons out
            // over the size it has now, as one leaves it or joins it.
            cell.holdsContent = holds && !placement.piece.isGroup
            cell.heldHeight = stretch?.id == id ? placement.length(of: Int(placement.piece.units)) : nil
            guard id != carried else { continue }
            if floating == id {
                // Put down: it settles from where it floats into its place.
                floating = nil
                cell.elevate(false)
                cell.lie(
                    at: drawn(placement.frame), along: scene.reduceMotion ? nil : CrestMotion.dragReorderSpring,
                    step: step)
                cell.layer?.zPosition = Depth.piece
            } else if cell.superview == nil {
                cell.frame = drawn(placement.frame)
                cell.layer?.zPosition = Depth.piece
                addSubview(cell)
                if spring != nil { cell.enter(step: step, reducesMotion: scene.reduceMotion) }
            } else {
                // The piece being sized stands at each size at once, as its
                // edge follows the pointer; the others glide to make room.
                cell.lie(at: drawn(placement.frame), along: id == resizing?.piece.id ? nil : spring, step: step)
            }
            tint(cell, for: placement, in: scene, animated: false)
        }
        for (id, cell) in cells where !shown.contains(id) && id != carried {
            cell.leave(step: step)
            cells[id] = nil
            drawn[id] = nil
            if floating == id { floating = nil }
        }
    }

    /// Of `ids` leaving the canvas, those a layout holds once, by what they
    /// are.
    private static func spares(in ids: [UUID], parts: [UUID: BrowserLayoutPart]) -> [BrowserLayoutPart: UUID] {
        var spares: [BrowserLayoutPart: UUID] = [:]
        for id in ids {
            guard let part = parts[id], part.standsOnce else { continue }
            spares[part] = id
        }
        return spares
    }

    /// The cell that draws `piece` as it stands in `form` where `plan`
    /// places it, on `line`'s columns across a row, made once, and drawn
    /// again only when what it draws changes.
    func cell(
        for piece: LayoutPiece, form: BrowserLayoutPieceForm, line: BrowserLayoutGrid? = nil,
        lines: Int = 1, band: BrowserLayoutBand = .none, laidOut: CGSize? = nil, in plan: BrowserLayoutPlan,
        painter: Painter, redraws: Bool
    ) -> PieceCell {
        let drawing = Drawing(
            piece: piece, form: form, line: line, lines: lines, band: band, laidOut: laidOut,
            followsPinnedTabs: piece.kind.role.countsTabRows && plan.followsPinnedTabs(piece),
            showsSpaceTitle: piece.kind.role.countsTabRows && plan.showsSpaceTitle,
            carried: piece.kind.holdsButtons || piece.isGroup ? session.drag?.carried(in: piece) ?? [] : [])
        if let cell = cells[piece.id] {
            if redraws || drawn[piece.id] != drawing {
                cell.show(painter.piece(drawing, plan))
                cell.round(Self.plateRadius(of: piece.kind, in: form))
                cell.clipsContent = Self.clipsContent(of: piece)
                drawn[piece.id] = drawing
            }
            return cell
        }
        let cell = PieceCell(content: painter.piece(drawing, plan), plateInset: Self.plateInset)
        cell.round(Self.plateRadius(of: piece.kind, in: form))
        cell.clipsContent = Self.clipsContent(of: piece)
        cell.direction = layerDirection
        cells[piece.id] = cell
        drawn[piece.id] = drawing
        return cell
    }

    /// Whether `piece` draws nothing past its plate: any but a button new files
    /// pile on, which draws their count over its corner, as the sidebar
    /// draws it.
    private static func clipsContent(of piece: LayoutPiece) -> Bool {
        !piece.buttons.contains { $0.part.command?.button?.view.carriesNewFiles == true }
    }

    /// The corners of the plate under `kind` in `form`: round the tiles of
    /// the pinned tabs, at the plate's edge across a bar and down a rail, and
    /// down a side as far out as the plate holds them in.
    static func plateRadius(of kind: LayoutPieceKind, in form: BrowserLayoutPieceForm) -> CGFloat {
        guard kind.role.standsAsPins else { return BrowserLayoutPlan.plateRadius }
        guard form == .column else { return max(0, BrowserLayoutPlan.chipRadius - plateInset) }
        return BrowserSidebarMetrics.layerCornerRadius() + BrowserLayoutPlan.tileInset - plateInset
    }

    /// The carried piece: over everything, no larger than aiming allows,
    /// the place it was picked up from under the pointer. A component
    /// carried down a wide side or nowhere shows itself as it starts down a
    /// sidebar, scaled down whole, as its tile shows it; anywhere else, and
    /// a command's button nowhere, it takes the shape of the place it would
    /// land, or rests across a bar.
    private func placeFloating(_ measure: Measure, scene: Scene, painter: Painter) {
        guard let drag = session.drag else {
            caption?.isHidden = true
            joining = nil
            placeLanding(nil, scene: scene, painter: painter)
            return
        }
        let joined = joinedFrame(by: drag, in: measure)
        let clears = joined != joining
        joining = joined
        let placement = drag.candidate != nil ? measure.frames.placement(of: drag.piece.id) : nil
        let showsSample =
            BrowserLayoutComponentSamples.standsInBothForms(drag.piece.kind) && (placement?.form ?? .column) == .column
        let laidOut = showsSample ? scene.samples.columnSize(of: drag.piece.kind) : nil
        let cell = cell(
            for: showsSample ? BrowserLayoutComponentSamples.columnPiece(like: drag.piece) : drag.piece,
            form: showsSample ? .column : placement?.form ?? .bar, line: placement?.line, lines: placement?.lines ?? 1,
            band: placement?.band ?? .none, laidOut: laidOut,
            in: measure.plan, painter: painter, redraws: false)
        cell.holdsContent = false
        let size =
            laidOut.map(Self.fittedSize)
            ?? Self.carriedSize(placement?.frame.size ?? restingSize(of: drag.piece, in: measure))
        let frame = carriedFrame(size, under: session.pointer, grab: drag.grab)
        cell.layer?.zPosition = Depth.carried
        if cell.superview == nil {
            // Out of the tray: it grows in under the pointer.
            cell.frame = frame
            addSubview(cell)
            cell.enter(step: step, reducesMotion: scene.reduceMotion)
        } else if floating != drag.piece.id || cell.frame.size != size || clears {
            cell.lie(at: frame, along: scene.reduceMotion ? nil : CrestMotion.dragReorderSpring, step: step)
        }
        floating = drag.piece.id
        cell.elevate(true)
        let problem = drag.target == nil ? nil : drag.problem
        cell.tint(
            color(CrestBrandTheme.flyout), border: problem == nil ? CrestLayout.hairline : 1.5,
            borderColor: color(problem == nil ? CrestColor.subtleBorder : CrestColor.danger), animated: true)
        cell.ring(nil)
        placeCaption(problem?.message, painter: painter)
        placeLanding(
            problem == nil && drag.target != nil ? landingFrame(of: drag.piece, in: measure) : nil, scene: scene,
            painter: painter)
    }

    /// The group `drag` would leave its piece in, as `measure` draws it, or nil
    /// where the piece would stand anywhere else.
    private func joinedFrame(by drag: BrowserLayoutEditorSession.Drag, in measure: Measure) -> CGRect? {
        guard drag.candidate != nil, case .layoutGroupTarget = drag.target else { return nil }
        return measure.frames.placements.first { !drag.carried(in: $0.piece).isEmpty && $0.piece.isGroup }?.frame
    }

    /// Where the carried `piece` would land in `measure`: its plate, or the
    /// gap a field or a group opens for a button carried into it.
    private func landingFrame(of piece: LayoutPiece, in measure: Measure) -> CGRect? {
        let id = piece.id
        if let placement = measure.frames.placement(of: id) {
            return placement.frame.shrunk(by: Self.plateInset)
        }
        let joined = (piece.actions?.cells ?? []).compactMap { measure.frames.button($0.id) }
        if let first = joined.first {
            return joined.dropFirst().reduce(first) { $0.union($1) }
        }
        for field in measure.frames.placements where field.piece.kind.holdsButtons {
            if let button = measure.frames.heldButtons(of: field, in: measure.plan).first(where: { $0.held.id == id }) {
                return button.frame
            }
        }
        return nil
    }

    /// Outlines `frame`, where the carried piece would land, in the Space's
    /// ink, gliding as the place moves; nil takes the outline away.
    private func placeLanding(_ frame: CGRect?, scene: Scene, painter: Painter) {
        guard let frame = frame.map(drawn) else {
            landing?.leave(step: step)
            landing = nil
            return
        }
        if let landing {
            landing.lie(at: frame, along: scene.reduceMotion ? nil : CrestMotion.dragReorderSpring, step: step)
            return
        }
        let outline = SectionCell(content: Color.clear)
        outline.direction = layerDirection
        outline.round(BrowserLayoutPlan.plateRadius)
        outline.frame = frame
        outline.layer?.zPosition = Depth.landing
        outline.tint(
            NSColor.clear.cgColor, border: Self.landingBorder, borderColor: color(painter.ink), animated: false)
        addSubview(outline)
        outline.enter(step: step, reducesMotion: scene.reduceMotion)
        landing = outline
    }

    private func placeCaption(_ message: LocalizedStringResource?, painter: Painter) {
        guard let message else {
            caption?.isHidden = true
            return
        }
        let content = painter.caption(message)
        let caption = caption ?? host(content)
        self.caption = caption
        caption.rootView = content
        caption.isHidden = false
        positionCaption()
    }

    /// A view that draws `content` over the canvas's pieces, which takes its
    /// frame from the canvas, or `reportsSize` for it.
    func host<Content: View>(_ content: Content, reportsSize: Bool = false) -> NSHostingView<Content> {
        let view = NSHostingView(rootView: content)
        view.sizingOptions = reportsSize ? [.intrinsicContentSize] : []
        view.safeAreaRegions = []
        view.wantsLayer = true
        view.layer?.zPosition = Depth.chrome
        addSubview(view)
        return view
    }

    // MARK: - Actions - Carrying

    /// Keeps the carried piece under the pointer at `point`.
    func follow(_ point: CGPoint) {
        guard let id = floating, let cell = cells[id], let drag = session.drag else { return }
        cell.follow(to: carriedFrame(cell.frame.size, under: point, grab: drag.grab).origin)
        positionCaption()
    }

    /// Where a piece `size` large draws with the place it was picked up
    /// from under `point`, or past the group it would join, whose buttons and
    /// the gap among them it leaves in sight, kept whole inside the canvas.
    private func carriedFrame(_ size: CGSize, under point: CGPoint, grab: UnitPoint) -> CGRect {
        var origin = CGPoint(
            x: min(max(point.x - grab.x * size.width, 0), max(0, bounds.width - size.width)),
            y: min(max(point.y - grab.y * size.height, 0), max(0, bounds.height - size.height)))
        if let joining {
            let below = joining.maxY + Self.chipGap
            origin.y = below + size.height <= bounds.height ? below : joining.minY - Self.chipGap - size.height
        }
        return drawn(CGRect(origin: origin, size: size))
    }

    /// The size `piece` rests at across a bar, which it takes while carried
    /// where it would land nowhere.
    private func restingSize(of piece: LayoutPiece, in measure: Measure) -> CGSize {
        let units = piece.controlColumns ?? piece.kind.bar?.standard ?? piece.units
        return CGSize(
            width: BrowserLayoutGrid.standard.span(max(1, Int(units))),
            height: measure.frames.height(of: piece, form: .bar))
    }

    /// `size`, cut to no wider or taller than a carried piece draws under
    /// the pointer.
    private static func carriedSize(_ size: CGSize) -> CGSize {
        CGSize(width: min(size.width, floatingWidest), height: min(size.height, floatingTallest))
    }

    /// `size` scaled down whole to no wider or taller than a carried piece
    /// draws under the pointer.
    private static func fittedSize(_ size: CGSize) -> CGSize {
        let scale = min(1, floatingWidest / max(size.width, 1), floatingTallest / max(size.height, 1))
        return CGSize(width: size.width * scale, height: size.height * scale)
    }

    private func positionCaption() {
        guard let caption, !caption.isHidden, let id = floating, let cell = cells[id] else { return }
        let frame = cell.frame
        caption.frame = CGRect(x: frame.midX - 200, y: frame.maxY + 8, width: 400, height: Self.captionHeight)
    }

    // MARK: - Actions - Input

    /// Takes presses over a piece, its badge and its grabbers, and lets every
    /// other press through to the editor beneath.
    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let superview, !isHidden else { return nil }
        return claims(read(convert(point, from: superview))) ? self : nil
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private func claims(_ point: CGPoint) -> Bool {
        guard let scene, scene.takesChanges, session.drag == nil else { return false }
        if [badgeRect, chipRect, shareLine?.hitRect].contains(where: { $0?.contains(point) == true }) { return true }
        if grip(at: point) != nil { return true }
        return measure?.frames.placement(at: point) != nil
    }

    override func mouseDown(with event: NSEvent) {
        let point = location(of: event)
        press = nil
        guard let scene, scene.takesChanges, session.drag == nil else { return }
        // A press with no move before it rests on what it presses.
        updateHover(at: point)
        if let id = hovered, badgeRect?.contains(point) == true, let placement = measure?.frames.placement(of: id) {
            session.remove(placement.piece)
            return
        }
        if let placement = grabbedPlacement, growRect?.contains(point) == true {
            session.resize(placement.growing(!placement.piece.grows))
            return
        }
        if chipRect?.contains(point) == true { return }
        if let line = shareLine, line.hitRect.contains(point) {
            sharing = line
            snappedShare = line.share
            placeShareLine()
            return
        }
        if let (placement, grip) = grip(at: point) {
            // Sizing a piece picks it.
            session.selected = .piece(placement.piece.id)
            resizing = placement
            resizingGrip = grip
            gripOffset = placement.form.isAcross ? point.x - placement.frame.maxX : point.y - placement.frame.maxY
            snapped = placement.piece
            isAtLimit = false
            placeGrips()
            return
        }
        if let measure, let hit = measure.frames.heldButton(at: point, in: measure.plan) {
            press = Press(
                id: hit.field.piece.id, point: point,
                held: hit.held.part.unsized(id: hit.held.id, hides: hit.held.hides), button: hit.held.id)
            return
        }
        guard let frames = measure?.frames, let placement = frames.placement(at: point) else { return }
        let button = frames.buttons(of: placement).first { $0.frame.contains(point) }?.button
        // A drag moves a group whole, and once the group is picked, takes the
        // button under it out.
        let taken = scene.selection == placement.piece.id && button?.part.command != nil ? button : nil
        press = Press(
            id: placement.piece.id, point: point,
            held: taken.map { $0.part.unsized(id: UUID(), cellID: $0.id, hides: $0.hides) }, button: button?.id)
    }

    override func mouseDragged(with event: NSEvent) {
        let point = location(of: event)
        if let resizing {
            size(resizing, by: resizingGrip, to: point)
            return
        }
        if let sharing {
            share(along: sharing, to: point)
            return
        }
        // Once lifted, the session follows the pointer to the release.
        guard let press, session.drag == nil, let measure,
            hypot(point.x - press.point.x, point.y - press.point.y) >= Self.liftDistance,
            let piece = press.held ?? measure.frames.placement(of: press.id)?.piece
        else { return }
        self.press = nil
        setHovered(nil)
        session.lift(
            piece, at: point, pressedAt: press.point,
            aim: BrowserLayoutEditorTargeting(plan: measure.plan, frame: measure.frame, frames: measure.frames))
        session.move(to: point, over: session.target(at: point))
    }

    override func mouseUp(with event: NSEvent) {
        // A press that never lifted its piece picks it.
        if let press, session.drag == nil { session.pick(press.button ?? press.id) }
        press = nil
        if sharing != nil {
            sharing = nil
            snappedShare = nil
            session.endSizing()
            placeShareLine()
            refreshHover()
            return
        }
        guard resizing != nil else { return }
        resizing = nil
        isAtLimit = false
        // A piece whose edge followed the grabber keeps the nearest size,
        // and glides to it.
        if stretch != nil {
            stretch = nil
            if let snapped { draft(snapped) } else { place(redraws: false) }
        }
        snapped = nil
        session.endSizing()
        refreshHover()
    }

    /// Lets go of a piece's grabber, or the line between two, while the button
    /// is still down, so moving on sizes nothing until another press. Answers
    /// whether it held one.
    private func releaseGrip() -> Bool {
        guard resizing != nil || sharing != nil else { return false }
        resizing = nil
        sharing = nil
        snappedShare = nil
        snapped = nil
        isAtLimit = false
        if stretch != nil {
            stretch = nil
            place(redraws: false)
        }
        placeShareLine()
        return true
    }

    override func mouseMoved(with event: NSEvent) {
        updateHover(at: location(of: event))
    }

    override func mouseExited(with event: NSEvent) {
        guard resizing == nil else { return }
        setHovered(nil)
    }

    /// Grow, Default Size and Remove, on a secondary click.
    override func menu(for event: NSEvent) -> NSMenu? {
        guard let scene, scene.takesChanges, session.drag == nil,
            let placement = measure?.frames.placement(at: location(of: event))
        else { return nil }
        return BrowserLayoutEditorPieceMenu(placement: placement, session: session)
    }

    func view(
        _ view: NSView, stringForToolTip tag: NSView.ToolTipTag, point: NSPoint, userData data: UnsafeMutableRawPointer?
    ) -> String {
        guard let placement = measure?.frames.placement(at: read(point)) else { return "" }
        return String(localized: placement.piece.title)
    }

    private func location(of event: NSEvent) -> CGPoint {
        read(convert(event.locationInWindow, from: nil))
    }

    // MARK: - Actions - Reading

    /// Where `rect` draws. The layout counts from the window's leading edge,
    /// and AppKit from its left one.
    func drawn(_ rect: CGRect) -> CGRect {
        rect.mirrored(in: width, reading: scene?.direction ?? .leftToRight)
    }

    /// Where `point`, as AppKit gives it, stands in the layout.
    func read(_ point: CGPoint) -> CGPoint {
        point.mirrored(in: width, reading: scene?.direction ?? .leftToRight)
    }

    /// How wide the layout is drawn.
    var width: CGFloat { measure?.frame.size.width ?? bounds.width }

    // MARK: - Actions - Colors

    /// Tints `cell` as `placement` rests: on its plate, lifted by the
    /// pointer, and ringed while selected. The widget deck down a side is a
    /// card of its own, with no plate under it.
    func tint(_ cell: PieceCell, for placement: Placement, in scene: Scene, animated: Bool) {
        let id = placement.piece.id
        let kind = placement.piece.kind
        let isSelected = scene.selection == id
        let plated =
            !(kind.role.standsAsCard && placement.form == .column)
            && (!kind.role.isEmptyRoom || placement.frame.width >= Self.flexiblePlateWidth)
        let fill: CGColor =
            plated ? color(hovered == id ? CrestColor.hover : CrestColor.chromeSurface) : NSColor.clear.cgColor
        cell.tint(fill, animated: animated)
        cell.ring(isSelected ? color(painter?.ink ?? .primary) : nil)
        cell.layer?.zPosition = isSelected ? Depth.selected : Depth.piece
    }

    /// `color` as the canvas's appearance draws it.
    func color(_ color: Color) -> CGColor {
        var resolved = NSColor.clear.cgColor
        effectiveAppearance.performAsCurrentDrawingAppearance {
            resolved = NSColor(color).cgColor
        }
        return resolved
    }
}
