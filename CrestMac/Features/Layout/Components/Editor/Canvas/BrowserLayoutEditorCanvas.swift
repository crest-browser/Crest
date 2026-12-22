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
        /// The layout every window wears, which the canvas draws while no
        /// piece is carried or sized.
        let layout: DeviceLayout?
        /// Where a layout stands in the editor at the window's size and its
        /// sides' widths, which the canvas asks of each layout it draws.
        let measure: Measuring
        let selection: UUID?
        let takesChanges: Bool
        /// How each component stands down a sidebar, which a piece carried
        /// there or nowhere shows.
        let samples: BrowserLayoutComponentSamples
        let reduceMotion: Bool
        /// Whether a bar's or a side's edge follows the pointer, which the
        /// canvas follows at once; let go, the region glides to the rows or
        /// the width it keeps.
        var followsEdge = false
    }

    /// The stacking of the canvas's layers: the regions' sections, the cards
    /// widgets share, the pieces, the piece carried, then its badge, grabbers
    /// and caption. Set once per view, so nothing is moved between
    /// superviews while a piece is carried.
    private enum Depth {
        static let section: CGFloat = -2
        static let piece: CGFloat = 0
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
        /// The size the piece lays itself out at, scaled down to fit the
        /// cell, or nil for the cell's own.
        let laidOut: CGSize?
        let followsPinnedTabs: Bool
        /// The button carried out of or into a field, which the field leaves
        /// a gap for.
        let carried: UUID?
    }

    /// A press on a piece, before it moves far enough to pick the piece up.
    private struct Press {
        /// The piece a click picks: the field, for a press on a button it
        /// holds.
        let id: UUID
        let point: CGPoint
        /// The button an address field holds under the press, which a drag
        /// lifts out of the field rather than the field.
        var held: LayoutPiece?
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
    private static let chipGap: CGFloat = 8
    /// The room between the remove badge and the grabber below it.
    private static let handleClearance: CGFloat = 2
    /// How far a grabber's drawing reaches past its line, for its shadow.
    private static let gripOutset: CGFloat = 6
    /// How faint the selected piece's other grabbers draw while one is held.
    private static let restingGripOpacity: CGFloat = 0.35
    /// The narrowest flexible space that shows a plate; narrower, it is the
    /// gap it keeps.
    private static let flexiblePlateWidth: CGFloat = 24
    /// The caption's height under the carried piece.
    private static let captionHeight: CGFloat = 26
    /// How far a piece's edge gives past its least before it stops, which
    /// it springs back from on release.
    private static let limitGive: CGFloat = 4

    // MARK: - Variables

    let session: BrowserLayoutEditorSession
    private var scene: Scene?
    private var painter: Painter?
    /// Where the layout the canvas draws stands: the window's, or the one a
    /// piece is carried or sized in.
    private var measure: Measure?
    /// The layout `measure` places.
    private var measured: DeviceLayout?
    /// How deep the bars stood when the canvas last drew them.
    private var drawnBars: (top: CGFloat, bottom: CGFloat)?
    /// How wide the sides laid their pieces out when the canvas last drew
    /// them, and whether an edge followed the pointer.
    private var drawnContent: (left: CGFloat, right: CGFloat)?
    private var drewFollowing = false
    private var cells: [UUID: PieceCell] = [:]
    /// What each cell draws, so a cell redraws only when that changes:
    /// the piece, its form, and for the Space's open tabs down a side,
    /// whether its pinned tabs stand above them.
    private var drawn: [UUID: Drawing] = [:]
    /// Each region's section, by its edge or corner.
    private var sections: [String: SectionCell] = [:]
    private var badge: NSHostingView<BrowserLayoutEditorRemoveBadge>?
    private var caption: NSHostingView<BrowserLayoutEditorProblemCaption>?
    /// The outline of where the carried piece would land.
    private var landing: SectionCell?
    /// The grabbers on the selected piece's edges and corner that move.
    private var grips: [BrowserLayoutEditorGrip: NSHostingView<BrowserLayoutEditorGripMark>] = [:]
    /// The grabber under the pointer.
    private var hoveredGrip: BrowserLayoutEditorGrip?
    private var chip: NSHostingView<BrowserLayoutEditorSizeChip>?
    /// Where Grow stands in the chip.
    private var growFrame: CGRect?
    private var isGrowHovered = false
    /// The piece carried, or settling where it was put down.
    private var floating: UUID?
    private var hovered: UUID?
    private var press: Press?
    /// The piece whose size a grabber is dragging, and that grabber.
    private var resizing: Placement?
    private var resizingGrip = BrowserLayoutEditorGrip.run
    /// How far past the end of its run the grabber was pressed, which it
    /// keeps from the pointer as it is dragged.
    private var gripOffset: CGFloat = 0
    /// The size the grabber last snapped to, so each snap ticks once: the
    /// size a piece whose edge follows the grabber keeps if let go.
    private var snapped: LayoutPiece?
    /// How long the piece being sized stands while its edge follows the
    /// grabber, and how long it stood when the canvas last drew it.
    private var stretch: BrowserLayoutEditorFrames.Stretch?
    private var drawnStretch: BrowserLayoutEditorFrames.Stretch?
    /// Whether the grabber held is dragged past where the piece stops.
    private var isAtLimit = false
    /// The line between the selected piece and the piece it grows beside,
    /// the one being dragged, the share it last snapped to, and the chip
    /// that reads it.
    private var shareMark: NSView?
    private var sharing: BrowserLayoutEditorShareLine?
    private var snappedShare: LayoutShare?
    private var shareChip: NSHostingView<BrowserLayoutEditorShareChip>?
    private var isShareHovered = false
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
            addToolTip(placement.frame, owner: self, userData: nil)
        }
    }

    /// Shakes the pieces with `ids` where they show, as a drag meets what
    /// they keep, or only what they draw where `contents`. Reduce Motion
    /// keeps them still; the session's haptic says it.
    private func shake(_ ids: [UUID], contents: Bool = false) {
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
    private func place(redraws: Bool) {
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
            let frame = rect.shrunk(by: Self.sectionInset)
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
    private static let plateInset: CGFloat = 1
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
        // a piece of a kind the layout holds once keeps its cell, which
        // glides to where it now stands, rather than fading out while a
        // twin fades in.
        let placed = Set(measure.frames.placements.map(\.piece.id))
        var spare = Self.spares(
            in: cells.keys.filter { !placed.contains($0) && $0 != carried && $0 != floating },
            kinds: drawn.mapValues(\.piece.kind))
        for placement in measure.frames.placements where cells[placement.piece.id] == nil {
            guard let old = spare.removeValue(forKey: placement.piece.kind) else { continue }
            cells[placement.piece.id] = cells.removeValue(forKey: old)
            drawn[placement.piece.id] = drawn.removeValue(forKey: old)
        }
        var shown = Set<UUID>()
        for placement in measure.frames.placements {
            let id = placement.piece.id
            shown.insert(id)
            let cell = cell(
                for: placement.piece, form: placement.form, line: placement.line, in: measure.plan, painter: painter,
                redraws: redraws)
            // While a piece is carried or sized, what each piece draws keeps
            // its size, so nothing in it is laid out again as it moves; one
            // whose edge follows its grabber lays out every row it shows,
            // the edge covering those past it.
            cell.holdsContent = holds
            cell.heldHeight = stretch?.id == id ? placement.length(of: Int(placement.piece.units)) : nil
            guard id != carried else { continue }
            if floating == id {
                // Put down: it settles from where it floats into its place.
                floating = nil
                cell.elevate(false)
                cell.lie(
                    at: placement.frame, along: scene.reduceMotion ? nil : CrestMotion.dragReorderSpring, step: step)
                cell.layer?.zPosition = Depth.piece
            } else if cell.superview == nil {
                cell.frame = placement.frame
                cell.layer?.zPosition = Depth.piece
                addSubview(cell)
                if spring != nil { cell.enter(step: step, reducesMotion: scene.reduceMotion) }
            } else {
                // The piece being sized stands at each size at once, as its
                // edge follows the pointer; the others glide to make room.
                cell.lie(at: placement.frame, along: id == resizing?.piece.id ? nil : spring, step: step)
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

    /// Of `ids` leaving the canvas, those of a kind a layout holds once, by
    /// their kind.
    private static func spares(in ids: [UUID], kinds: [UUID: LayoutPieceKind]) -> [LayoutPieceKind: UUID] {
        var spares: [LayoutPieceKind: UUID] = [:]
        for id in ids {
            guard let kind = kinds[id], !kind.allowsMany else { continue }
            spares[kind] = id
        }
        return spares
    }

    /// The cell that draws `piece` as it stands in `form` where `plan`
    /// places it, on `line`'s columns across a row, made once, and drawn
    /// again only when what it draws changes.
    private func cell(
        for piece: LayoutPiece, form: BrowserLayoutPieceForm, line: BrowserLayoutGrid? = nil,
        laidOut: CGSize? = nil, in plan: BrowserLayoutPlan, painter: Painter, redraws: Bool
    ) -> PieceCell {
        let drawing = Drawing(
            piece: piece, form: form, line: line, laidOut: laidOut,
            followsPinnedTabs: piece.kind.role.countsTabRows && plan.followsPinnedTabs(piece),
            carried: piece.kind.holdsButtons ? session.drag?.piece.id : nil)
        if let cell = cells[piece.id] {
            if redraws || drawn[piece.id] != drawing {
                cell.show(painter.piece(drawing, plan))
                cell.round(Self.plateRadius(of: piece.kind, in: form))
                drawn[piece.id] = drawing
            }
            return cell
        }
        let cell = PieceCell(content: painter.piece(drawing, plan), plateInset: Self.plateInset)
        cell.round(Self.plateRadius(of: piece.kind, in: form))
        // A button new files pile on draws their count over its corner, as
        // the sidebar draws it.
        cell.clipsContent = piece.kind.command?.carriesNewFiles != true
        cell.direction = layerDirection
        cells[piece.id] = cell
        drawn[piece.id] = drawing
        return cell
    }

    /// The corners of the plate under `kind` in `form`: round the tiles of
    /// the pinned tabs down a side, as far out as the plate holds them in.
    private static func plateRadius(of kind: LayoutPieceKind, in form: BrowserLayoutPieceForm) -> CGFloat {
        guard kind.role.standsAsPins, form == .column else { return BrowserLayoutPlan.plateRadius }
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
            placeLanding(nil, scene: scene, painter: painter)
            return
        }
        let placement = drag.candidate != nil ? measure.frames.placement(of: drag.piece.id) : nil
        let showsSample =
            BrowserLayoutComponentSamples.standsInBothForms(drag.piece.kind) && (placement?.form ?? .column) == .column
        let laidOut = showsSample ? scene.samples.columnSize(of: drag.piece.kind) : nil
        let cell = cell(
            for: showsSample ? BrowserLayoutComponentSamples.columnPiece(like: drag.piece) : drag.piece,
            form: showsSample ? .column : placement?.form ?? .bar, line: placement?.line, laidOut: laidOut,
            in: measure.plan, painter: painter, redraws: false)
        cell.holdsContent = false
        let size =
            laidOut.map(Self.fittedSize) ?? Self.carriedSize(placement?.frame.size ?? restingSize(of: drag.piece))
        let frame = CGRect(origin: origin(of: size, under: session.pointer, grab: drag.grab), size: size)
        cell.layer?.zPosition = Depth.carried
        if cell.superview == nil {
            // Out of the tray: it grows in under the pointer.
            cell.frame = frame
            addSubview(cell)
            cell.enter(step: step, reducesMotion: scene.reduceMotion)
        } else if floating != drag.piece.id || cell.frame.size != size {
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
            problem == nil && drag.target != nil ? landingFrame(of: drag.piece.id, in: measure) : nil, scene: scene,
            painter: painter)
    }

    /// Where the carried piece `id` would land in `measure`: its plate, or
    /// the gap a field opens for a button carried into it.
    private func landingFrame(of id: UUID, in measure: Measure) -> CGRect? {
        if let placement = measure.frames.placement(of: id) {
            return placement.frame.shrunk(by: Self.plateInset)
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
        guard let frame else {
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
        if let caption {
            caption.rootView = painter.caption(message)
        } else {
            let caption = NSHostingView(rootView: painter.caption(message))
            caption.sizingOptions = []
            caption.safeAreaRegions = []
            caption.wantsLayer = true
            caption.layer?.zPosition = Depth.chrome
            addSubview(caption)
            self.caption = caption
        }
        caption?.isHidden = false
        positionCaption()
    }

    // MARK: - Actions - Carrying

    /// Keeps the carried piece under the pointer at `point`.
    private func follow(_ point: CGPoint) {
        guard let id = floating, let cell = cells[id], let drag = session.drag else { return }
        cell.follow(to: origin(of: cell.frame.size, under: point, grab: drag.grab))
        positionCaption()
    }

    /// Where a piece `size` large stands with the place it was picked up
    /// from under `point`, kept whole inside the canvas.
    private func origin(of size: CGSize, under point: CGPoint, grab: UnitPoint) -> CGPoint {
        CGPoint(
            x: min(max(point.x - grab.x * size.width, 0), max(0, bounds.width - size.width)),
            y: min(max(point.y - grab.y * size.height, 0), max(0, bounds.height - size.height)))
    }

    /// The size `piece` rests at across a bar, which it takes while carried
    /// where it would land nowhere.
    private func restingSize(of piece: LayoutPiece) -> CGSize {
        let units = piece.kind.controlUnits ?? piece.kind.bar?.standard ?? piece.units
        return CGSize(width: BrowserLayoutGrid.standard.span(max(1, Int(units))), height: BrowserLayoutPlan.unit)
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
        return claims(convert(point, from: superview)) ? self : nil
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
            press = Press(id: hit.field.piece.id, point: point, held: hit.held.kind.unsized(id: hit.held.id))
            return
        }
        guard let placement = measure?.frames.placement(at: point) else { return }
        press = Press(id: placement.piece.id, point: point)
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
        if let press, session.drag == nil { session.selected = .piece(press.id) }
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
        guard let placement = measure?.frames.placement(at: point) else { return "" }
        return String(localized: placement.piece.kind.title)
    }

    private func location(of event: NSEvent) -> CGPoint {
        convert(event.locationInWindow, from: nil)
    }

    // MARK: - Actions - Sizing

    /// Sizes `placement`'s piece by `grip` to reach `point` from its
    /// leading or top edge: along its run in whole columns across a row or
    /// cells down a side, growing into what is left once dragged past its
    /// largest size or to the end of its row or column; and across a wide
    /// side in whole columns, taking the width it is left once it reaches
    /// the side's end, or from its trailing edge back, leaving the columns
    /// before it empty. Dragged past its least, its grabber and its chip's
    /// count turn red and the piece shakes; pushed below the pins it holds,
    /// the pins shake. A piece whose edge follows the grabber stands as long
    /// as the pointer reaches, between its least and largest sizes, each
    /// row it crosses showing as far as the edge has reached.
    private func size(_ placement: Placement, by grip: BrowserLayoutEditorGrip, to point: CGPoint) {
        var piece = placement.piece
        var kept: LayoutPiece?
        var atLimit = false
        if grip.sizesRun, let span = placement.span {
            let isAcross = placement.form.isAcross
            let extent = (isAcross ? point.x - placement.frame.minX : point.y - placement.frame.minY) - gripOffset
            let reached = placement.units(in: extent)
            let units = min(max(Int(reached.rounded()), span.minimum), span.maximum)
            atLimit = reached < CGFloat(span.minimum) - 0.5
            let end = isAcross ? placement.reach.maxX : placement.reach.maxY
            let reachesEnd = (isAcross ? point.x : point.y) >= end - BrowserLayoutPlan.unit / 2
            let largest = placement.length(of: span.maximum)
            let grows = span.grows && (extent >= largest + BrowserLayoutPlan.unit / 2 || reachesEnd)
            if placement.followsGrabber, !grows {
                // Below its least the edge gives a little, then stops.
                let length = min(max(extent, placement.length(of: span.minimum) - Self.limitGive), largest)
                let shown = min(
                    max(Int((placement.units(in: length) - 0.01).rounded(.up)), span.minimum), span.maximum)
                stretch = .init(id: piece.id, length: length)
                kept = piece.sized(units: units, grows: false)
                piece = piece.sized(units: shown, grows: false)
            } else {
                stretch = nil
                piece = piece.sized(units: units, grows: grows)
            }
        }
        if grip.sizesColumns, grip.isLeading, let leading = placement.leadingColumns, let grid = placement.grid {
            // The leading edge snaps to a column's start, the trailing kept.
            let origin = placement.frame.minX - CGFloat(placement.firstColumn) * grid.pitch
            let reached = (point.x - origin) / grid.pitch
            let first = min(max(Int(reached.rounded()), leading.lowerBound), leading.upperBound)
            atLimit = atLimit || reached > CGFloat(leading.upperBound) + 0.5
            let end = placement.firstColumn + placement.columnCount
            let breadth = piece.breadth == 0 ? 0 : end - first
            let lead = first - leading.lowerBound
            piece = piece.sized(breadth: breadth, lead: lead)
            kept = kept?.sized(breadth: breadth, lead: lead)
        } else if grip.sizesColumns, let columns = placement.columns, let grid = placement.grid {
            let reached = (point.x - placement.frame.minX + grid.gap) / grid.pitch
            let count = min(max(Int(reached.rounded()), columns.lowerBound), columns.upperBound)
            atLimit = atLimit || reached < CGFloat(columns.lowerBound) - 0.5
            // One that reaches the side's far end takes what it is left,
            // as the core keeps it.
            piece = piece.sized(breadth: count)
            kept = kept?.sized(breadth: count)
        }
        // Each new size the grabber snaps to ticks once under the pointer.
        let settled = kept ?? piece
        if let snapped, snapped != settled {
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        }
        snapped = settled
        draft(piece)
        let heldByPins = !atLimit && grip.sizesRun && isHeldByPins(placement, at: point)
        if (atLimit || heldByPins) != isAtLimit {
            isAtLimit = atLimit || heldByPins
            if isAtLimit {
                shake([piece.id], contents: heldByPins)
                NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
            }
            placeGrips()
            placeChip()
        }
    }

    /// Splits the room the two pieces either side of `line` share where the
    /// line is dragged to `point`, snapped to quarters and thirds, each new
    /// share ticking once under the pointer.
    private func share(along line: BrowserLayoutEditorShareLine, to point: CGPoint) {
        let share = line.share(at: point)
        guard share != snappedShare else { return }
        snappedShare = share
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        session.draftShare(line.first.piece, with: line.second.piece, share: share)
        placeShareLine()
    }

    /// Whether the pins `placement`'s piece holds stand it longer than its
    /// grabber at `point` reaches, as drafted now.
    private func isHeldByPins(_ placement: Placement, at point: CGPoint) -> Bool {
        guard placement.holdsPins, let drafted = measure?.frames.placement(of: placement.piece.id) else {
            return false
        }
        let isAcross = placement.form.isAcross
        let reached = (isAcross ? point.x : point.y) - gripOffset
        let end = isAcross ? drafted.frame.maxX : drafted.frame.maxY
        return reached < end - BrowserLayoutPlan.unit / 2
    }

    /// Has the session draw `piece` at its size, and draws the piece being
    /// sized as long as its edge stands, which the session's draft doesn't
    /// change between sizes.
    private func draft(_ piece: LayoutPiece) {
        let drafted = session.sizing
        session.size(piece)
        if session.sizing == drafted, stretch != drawnStretch { place(redraws: false) }
    }

    /// The grabbers `placement`'s piece shows: each edge and corner of it
    /// that moves.
    private static func grips(of placement: Placement) -> [BrowserLayoutEditorGrip] {
        BrowserLayoutEditorGrip.all.filter { $0.isOffered(by: placement) }
    }

    // MARK: - Actions - Hover

    private func refreshHover() {
        guard let window else { return }
        updateHover(at: convert(window.mouseLocationOutsideOfEventStream, from: nil))
    }

    private func updateHover(at point: CGPoint) {
        guard let scene, scene.takesChanges, session.drag == nil else {
            setHovered(nil)
            return
        }
        // The piece being sized keeps its grabbers and chip, which follow
        // its edges as they snap.
        if resizing != nil {
            placeGrips()
            placeChip()
            return
        }
        // The line between two growing pieces takes the pointer before
        // either piece.
        setShareHovered(shareLine?.hitRect.contains(point) == true)
        if isShareHovered {
            setHovered(nil)
            return
        }
        // The selected piece's chip stands outside it, and its own.
        if chipRect?.contains(point) == true {
            setHovered(nil)
            setGrowHovered(growRect?.contains(point) == true)
            return
        }
        // A grabber stands on the ring's line, past its piece's edge, and
        // the badge on its corner.
        if let (placement, _) = grip(at: point) {
            setHovered(placement.piece.id)
            setGrowHovered(false)
            setGripHovered(at: point)
            return
        }
        if hovered != nil, badgeRect?.contains(point) == true {
            setGrowHovered(false)
            setGripHovered(at: point)
            return
        }
        setHovered(measure?.frames.placement(at: point)?.piece.id)
        setGrowHovered(false)
        setGripHovered(at: point)
    }

    /// Thickens the selected piece's grabber the pointer is over.
    private func setGripHovered(at point: CGPoint) {
        let over = grip(at: point).flatMap { $0.placement.piece.id == grabbedPlacement?.piece.id ? $0.grip : nil }
        guard over != hoveredGrip else { return }
        hoveredGrip = over
        placeGrips()
    }

    private func setGrowHovered(_ isHovered: Bool) {
        guard isHovered != isGrowHovered else { return }
        isGrowHovered = isHovered
        placeChip()
    }

    private func setHovered(_ id: UUID?) {
        let changed = id != hovered
        hovered = id
        if changed, let scene, let measure {
            for placement in measure.frames.placements {
                if let cell = cells[placement.piece.id], placement.piece.id != floating {
                    tint(cell, for: placement, in: scene, animated: true)
                }
            }
        }
        placeBadge()
        placeGrips()
        placeChip()
        if changed { window?.invalidateCursorRects(for: self) }
    }

    private var hoveredPlacement: Placement? {
        hovered.flatMap { measure?.frames.placement(of: $0) }
    }

    /// Where the hovered piece's badge stands: on its top trailing corner,
    /// kept inside the canvas.
    private var badgeRect: CGRect? {
        guard let placement = hoveredPlacement, !placement.piece.kind.isRequired else { return nil }
        let size = BrowserLayoutEditorRemoveBadge.size
        return CGRect(
            x: placement.frame.maxX - size + 6, y: max(1, placement.frame.minY - 6), width: size, height: size)
    }

    /// The grabber that takes a press at `point`, and its piece's place:
    /// the selected piece's first, then those of the piece under the
    /// pointer, which resizes without being picked first.
    private func grip(at point: CGPoint) -> (placement: Placement, grip: BrowserLayoutEditorGrip)? {
        for placement in [grabbedPlacement, hoveredPlacement].compactMap({ $0 }) {
            let ring = Self.ring(of: placement)
            let radius = Self.ringRadius(of: placement)
            if let grip = Self.grips(of: placement).first(where: {
                $0.hitRect(of: placement, around: ring, radius: radius).contains(point)
            }) {
                return (placement, grip)
            }
        }
        return nil
    }

    /// The line of the ring round `placement`'s plate, where its grabbers
    /// stand.
    private static func ring(of placement: Placement) -> CGRect {
        placement.frame.insetBy(dx: -ringLine, dy: -ringLine)
    }

    /// How round the corners of the ring round `placement`'s plate are
    /// along its line.
    private static func ringRadius(of placement: Placement) -> CGFloat {
        plateRadius(of: placement.piece.kind, in: placement.form) + PieceCell.ringGap + PieceCell.ringWidth / 2
    }

    /// How far past a piece's edge the line of the ring round its plate
    /// runs, where its grabbers stand.
    private static var ringLine: CGFloat {
        PieceCell.ringGap + PieceCell.ringWidth / 2 - plateInset
    }

    private func placeBadge() {
        guard let rect = badgeRect, let painter else {
            badge?.isHidden = true
            return
        }
        if badge == nil {
            let badge = NSHostingView(rootView: painter.badge())
            badge.sizingOptions = []
            badge.safeAreaRegions = []
            badge.wantsLayer = true
            badge.layer?.zPosition = Depth.chrome
            addSubview(badge)
            self.badge = badge
        }
        guard let badge else { return }
        badge.frame = rect
        badge.isHidden = false
    }

    /// The piece whose grabbers show: the one being sized, or the selected
    /// one where it takes more than one size.
    private var grabbedPlacement: Placement? {
        guard let id = resizing?.piece.id ?? scene?.selection,
            let placement = measure?.frames.placement(of: id), !Self.grips(of: placement).isEmpty
        else { return nil }
        return placement
    }

    /// Draws the grabbers on the selected piece's edges and corner that
    /// move, on the line of the ring round its plate: an edge's along its
    /// straight run, clear of the corner's, and below the remove badge on
    /// the corner above it. While one is held, the others fade.
    private func placeGrips() {
        placeShareLine()
        let placement = session.drag == nil ? grabbedPlacement : nil
        let offered = placement.map(Self.grips(of:)) ?? []
        let corners = BrowserLayoutEditorGrip.Corners(
            leading: offered.contains(.leadingCorner), trailing: offered.contains(.corner))
        for grip in BrowserLayoutEditorGrip.all {
            guard let placement, offered.contains(grip),
                let path = path(of: grip, on: placement, beside: corners)
            else {
                grips[grip]?.isHidden = true
                continue
            }
            let isHeld = resizing != nil && resizingGrip == grip
            let frame = path.boundingRect.insetBy(dx: -Self.gripOutset, dy: -Self.gripOutset)
            let mark = BrowserLayoutEditorGripMark(
                path: path.offsetBy(dx: -frame.minX, dy: -frame.minY), isHovered: hoveredGrip == grip,
                isHeld: isHeld, isAtLimit: isHeld && isAtLimit)
            let view = grips[grip] ?? makeGrip(grip, mark)
            view.rootView = mark
            view.frame = frame
            view.alphaValue = resizing == nil || isHeld ? 1 : Self.restingGripOpacity
            view.isHidden = false
        }
    }

    /// The line `grip` draws on `placement`'s piece, an edge's kept below
    /// the remove badge on the corner above it.
    private func path(
        of grip: BrowserLayoutEditorGrip, on placement: Placement, beside: BrowserLayoutEditorGrip.Corners
    ) -> Path? {
        let ring = Self.ring(of: placement)
        guard let path = grip.path(of: placement, around: ring, radius: Self.ringRadius(of: placement), beside: beside)
        else { return nil }
        guard !grip.isCorner, grip.movesTrailing(placement), hovered == placement.piece.id, let badge = badgeRect
        else { return path }
        let line = path.boundingRect
        let top = max(line.minY, badge.maxY + Self.handleClearance)
        guard line.maxY - top >= BrowserLayoutEditorGrip.least else { return nil }
        var kept = Path()
        kept.move(to: CGPoint(x: line.midX, y: top))
        kept.addLine(to: CGPoint(x: line.midX, y: line.maxY))
        return kept
    }

    private func makeGrip(_ grip: BrowserLayoutEditorGrip, _ mark: BrowserLayoutEditorGripMark)
        -> NSHostingView<BrowserLayoutEditorGripMark>
    {
        let view = NSHostingView(rootView: mark)
        view.sizingOptions = []
        view.safeAreaRegions = []
        view.wantsLayer = true
        view.layer?.zPosition = Depth.chrome
        addSubview(view)
        grips[grip] = view
        return view
    }

    /// Where the selected piece's size chip stands: past the side of the
    /// piece that faces the page, below a piece in a bar along the window's
    /// top, above one along its bottom, and beside one down a rail.
    private var chipRect: CGRect? {
        guard grabbedPlacement != nil, let chip, !chip.isHidden else { return nil }
        return chip.frame
    }

    /// Where Grow stands on the selected piece's chip.
    private var growRect: CGRect? {
        guard let chip = chipRect, let growFrame else { return nil }
        return growFrame.offsetBy(dx: chip.minX, dy: chip.minY)
    }

    private func placeChip() {
        guard let placement = grabbedPlacement, session.drag == nil else {
            chip?.isHidden = true
            growFrame = nil
            return
        }
        // The piece at its size now, the draft's while a grabber is held:
        // its columns across a wide side, and its units along its run.
        let span = placement.span
        let canGrow = span?.grows ?? false
        // A piece whose edge follows its grabber names the size it keeps.
        let sized = stretch?.id == placement.piece.id ? snapped ?? placement.piece : placement.piece
        // Pins past a piece's size stand it larger, which the chip reads;
        // while a grabber is held it names the size the piece would keep.
        let units = span.flatMap { span -> Int? in
            guard span.maximum > span.minimum || placement.holdsPins else { return nil }
            guard placement.holdsPins, resizing == nil else { return Int(sized.units) }
            return placement.standingUnits
        }
        // A piece that takes both rows of its bar reads its columns by its
        // rows, as one down a wide side does.
        let byRows = placement.lines > 1 && units != nil
        let content = BrowserLayoutEditorSizeChip(
            units: byRows ? placement.lines : units,
            columns: byRows ? units : placement.columns == nil ? nil : placement.columnCount, canGrow: canGrow,
            grows: placement.piece.grows, isAcross: placement.form.isAcross, isGrowHovered: isGrowHovered,
            isAtLimit: resizing != nil && isAtLimit, placesGrow: { [weak self] in self?.growFrame = $0 })
        if !canGrow { growFrame = nil }
        let chip = chip ?? makeChip(content)
        chip.rootView = content
        let size = chip.intrinsicContentSize
        let frame = placement.frame
        let gap = Self.chipGap
        var origin: CGPoint
        if placement.form.isAcross, !placement.form.isInSide {
            let below = frame.midY < bounds.midY
            // Clear of the grabber on the bar's inner edge.
            let center = CGPoint(x: frame.midX, y: frame.midY)
            let bar = measure.flatMap { measure in
                [measure.frame.top, measure.frame.bottom].first { $0.contains(center) }
            }
            let clearance = BrowserLayoutEditorGrabber.hoverThickness / 2 + gap
            let y =
                below
                ? max(frame.maxY + gap, (bar?.maxY ?? 0) + clearance)
                : min(frame.minY - gap, (bar?.minY ?? bounds.maxY) - clearance) - size.height
            origin = CGPoint(x: frame.midX - size.width / 2, y: y)
        } else if placement.form.isRail {
            // Under the piece, clear of its grabber, rather than beside the
            // rail over the editor's own controls; over it where the window
            // ends first.
            let clearance = BrowserLayoutEditorGrabber.hoverThickness / 2 + gap
            let below = frame.maxY + clearance
            let y = below + size.height <= bounds.maxY - 4 ? below : frame.minY - clearance - size.height
            origin = CGPoint(x: frame.midX - size.width / 2, y: y)
        } else {
            // Past the side, clear of its width grip, rather than over the
            // pieces under a row.
            let outset = placement.form.isRail ? 0 : BrowserLayoutPlan.sideInset
            let reach = placement.reach.insetBy(dx: -outset, dy: 0)
            let after = frame.midX < bounds.midX
            origin = CGPoint(
                x: after ? reach.maxX + 2 * gap : reach.minX - 2 * gap - size.width, y: frame.midY - size.height / 2)
        }
        origin.x = min(max(origin.x, 4), bounds.maxX - size.width - 4)
        origin.y = min(max(origin.y, 4), bounds.maxY - size.height - 4)
        chip.frame = CGRect(origin: origin, size: size)
        chip.isHidden = false
    }

    private func makeChip(_ content: BrowserLayoutEditorSizeChip) -> NSHostingView<BrowserLayoutEditorSizeChip> {
        let chip = NSHostingView(rootView: content)
        // It reports its size, which the canvas gives it.
        chip.sizingOptions = [.intrinsicContentSize]
        chip.safeAreaRegions = []
        chip.wantsLayer = true
        chip.layer?.zPosition = Depth.chrome
        addSubview(chip)
        self.chip = chip
        return chip
    }

    override func resetCursorRects() {
        if let line = shareLine { addCursorRect(line.hitRect, cursor: line.cursor) }
        if let rect = growRect { addCursorRect(rect, cursor: .pointingHand) }
        // The corner's last, so it wins where it meets an edge's.
        for placement in [hoveredPlacement, grabbedPlacement].compactMap({ $0 }) {
            let ring = Self.ring(of: placement)
            let radius = Self.ringRadius(of: placement)
            for grip in Self.grips(of: placement).reversed() {
                addCursorRect(
                    grip.hitRect(of: placement, around: ring, radius: radius), cursor: grip.cursor(for: placement))
            }
        }
    }

    // MARK: - Actions - Sharing

    /// The line between the selected piece and the one it grows beside,
    /// while nothing is carried or sized.
    private var shareLine: BrowserLayoutEditorShareLine? {
        guard session.drag == nil, resizing == nil, let id = sharing?.first.piece.id ?? scene?.selection,
            let measure
        else { return nil }
        return BrowserLayoutEditorShareLine.line(in: measure.frames, for: id)
    }

    private func setShareHovered(_ isHovered: Bool) {
        guard isHovered != isShareHovered else { return }
        isShareHovered = isHovered
        placeShareLine()
    }

    /// Draws the share line in Crest blue, thicker under the pointer or
    /// while dragged, the chip on it reading both shares while it is.
    private func placeShareLine() {
        guard let line = shareLine else {
            if shareMark?.isHidden == false { window?.invalidateCursorRects(for: self) }
            shareMark?.isHidden = true
            shareChip?.isHidden = true
            return
        }
        let widened: CGFloat = sharing != nil || isShareHovered ? 1 : 0
        let rect = line.rect.insetBy(dx: line.isAcross ? -widened : 0, dy: line.isAcross ? 0 : -widened)
        let mark = shareMark ?? makeShareMark()
        if mark.isHidden || mark.frame != rect { window?.invalidateCursorRects(for: self) }
        mark.frame = rect
        mark.layer?.cornerRadius = min(rect.width, rect.height) / 2
        mark.layer?.backgroundColor = color(BrowserLayoutEditorGrabber.held)
        mark.isHidden = false
        guard sharing != nil else {
            shareChip?.isHidden = true
            return
        }
        let content = BrowserLayoutEditorShareChip(share: line.share)
        let chip = shareChip ?? makeShareChip(content)
        chip.rootView = content
        let size = chip.intrinsicContentSize
        var origin = CGPoint(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2)
        origin.x = min(max(origin.x, 4), bounds.maxX - size.width - 4)
        origin.y = min(max(origin.y, 4), bounds.maxY - size.height - 4)
        chip.frame = CGRect(origin: origin, size: size)
        chip.isHidden = false
    }

    private func makeShareMark() -> NSView {
        let mark = NSView()
        mark.wantsLayer = true
        mark.layer?.zPosition = Depth.chrome
        addSubview(mark)
        shareMark = mark
        return mark
    }

    private func makeShareChip(_ content: BrowserLayoutEditorShareChip)
        -> NSHostingView<BrowserLayoutEditorShareChip>
    {
        let chip = NSHostingView(rootView: content)
        chip.sizingOptions = [.intrinsicContentSize]
        chip.safeAreaRegions = []
        chip.wantsLayer = true
        chip.layer?.zPosition = Depth.chrome
        addSubview(chip)
        shareChip = chip
        return chip
    }

    // MARK: - Actions - Colors

    /// Tints `cell` as `placement` rests: on its plate, lifted by the
    /// pointer, and ringed while selected. The widget deck down a side is a
    /// card of its own, with no plate under it.
    private func tint(_ cell: PieceCell, for placement: Placement, in scene: Scene, animated: Bool) {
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
    }

    /// `color` as the canvas's appearance draws it.
    private func color(_ color: Color) -> CGColor {
        var resolved = NSColor.clear.cgColor
        effectiveAppearance.performAsCurrentDrawingAppearance {
            resolved = NSColor(color).cgColor
        }
        return resolved
    }
}
