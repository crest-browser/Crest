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
        let measure: @MainActor (DeviceLayout) -> Measure
        let selection: UUID?
        let takesChanges: Bool
        let reduceMotion: Bool
    }

    /// The stacking of the canvas's layers: the regions' sections, the cards
    /// widgets share, the pieces, the piece carried, then its badge, handle
    /// and caption. Set once per view, so nothing is moved between
    /// superviews while a piece is carried.
    private enum Depth {
        static let section: CGFloat = -2
        static let piece: CGFloat = 0
        static let carried: CGFloat = 10
        static let chrome: CGFloat = 20
    }

    /// What draws each cell's content.
    struct Painter {
        /// A piece as it stands in a form where a plan places it.
        let piece: (LayoutPiece, BrowserLayoutPieceForm, BrowserLayoutPlan) -> BrowserLayoutEditorPieceContent
        let badge: () -> BrowserLayoutEditorRemoveBadge
        let caption: (LocalizedStringResource?) -> BrowserLayoutEditorProblemCaption
        /// Whether the canvas draws in a dark scheme.
        let isDark: Bool
        /// The Space's ink, which rings the selected piece.
        let ink: Color
    }

    /// What a piece's cell draws.
    private struct Drawing: Equatable {
        let piece: LayoutPiece
        let form: BrowserLayoutPieceForm
        let followsPinnedTabs: Bool
    }

    /// A press on a piece, before it moves far enough to pick the piece up.
    private struct Press {
        let id: UUID
        let point: CGPoint
    }

    // MARK: - Static Variables

    /// The widest a carried piece draws away from anywhere it would land.
    private static let floatingWidest: CGFloat = 220
    /// How far a press moves before it picks its piece up.
    private static let liftDistance: CGFloat = 3
    /// How far either side of a piece's growing edge its handle takes a
    /// press.
    private static let handleReach: CGFloat = 6
    /// The longest the selected piece's grabber runs along its edge, and
    /// the shortest it shows.
    private static let grabberLength: CGFloat = 24
    private static let grabberLeast: CGFloat = 10
    /// The room between a piece and its size chip.
    private static let chipGap: CGFloat = 8
    /// The room between the remove badge and the size handle below it.
    private static let handleClearance: CGFloat = 2
    /// The narrowest flexible space that shows a plate; narrower, it is the
    /// gap it keeps.
    private static let flexiblePlateWidth: CGFloat = 24
    /// The caption's height under the carried piece.
    private static let captionHeight: CGFloat = 26

    // MARK: - Variables

    let session: BrowserLayoutEditorSession
    private var scene: Scene?
    private var painter: Painter?
    /// Where the layout the canvas draws stands: the window's, or the one a
    /// piece is carried or sized in.
    private var measure: Measure?
    /// The layout `measure` places.
    private var measured: DeviceLayout?
    private var cells: [UUID: PieceCell] = [:]
    /// What each cell draws, so a cell redraws only when that changes:
    /// the piece, its form, and for the Space's open tabs down a side,
    /// whether its pinned tabs stand above them.
    private var drawn: [UUID: Drawing] = [:]
    /// Each region's section, by its edge or corner.
    private var sections: [String: SectionCell] = [:]
    private var badge: NSHostingView<BrowserLayoutEditorRemoveBadge>?
    private var caption: NSHostingView<BrowserLayoutEditorProblemCaption>?
    /// The grabber on the selected piece's growing edge.
    private let handle = NSView()
    /// Whether the pointer is over the grabber.
    private var isHandleHovered = false
    private var chip: NSHostingView<BrowserLayoutEditorSizeChip>?
    /// Where Grow stands in the chip.
    private var growFrame: CGRect?
    private var isGrowHovered = false
    /// The piece carried, or settling where it was put down.
    private var floating: UUID?
    private var hovered: UUID?
    private var press: Press?
    /// The piece whose size its handle is dragging.
    private var resizing: Placement?
    /// The size the handle last snapped to, so each snap ticks once.
    private var snapped: (units: Int, grows: Bool)?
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
        // The editor's grabber, drawn on a layer so it follows the piece's
        // edge as it snaps.
        handle.wantsLayer = true
        handle.layer?.borderWidth = CrestLayout.hairline
        handle.layer?.borderColor = NSColor(BrowserLayoutEditorGrabber.edge).cgColor
        handle.layer?.shadowColor = NSColor.black.cgColor
        handle.layer?.shadowOpacity = Float(BrowserLayoutEditorGrabber.shadowOpacity)
        handle.layer?.shadowRadius = BrowserLayoutEditorGrabber.shadowRadius
        handle.layer?.shadowOffset = CGSize(width: 0, height: -BrowserLayoutEditorGrabber.shadowDrop)
        handle.layer?.zPosition = Depth.chrome
        handle.isHidden = true
        addSubview(handle)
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
    /// they keep. Reduce Motion keeps them still; the session's haptic says it.
    private func shake(_ ids: [UUID]) {
        guard scene?.reduceMotion == false else { return }
        for id in ids { cells[id]?.shake() }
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
        let measure = scene.measure(layout)
        let moves = measured.map { $0 != layout } ?? false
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
        // The selected piece's grabber and chip stand by it, wherever the
        // pointer is.
        placeHandle()
        placeChip()
        window?.invalidateCursorRects(for: self)
    }

    /// Each open region's section: a soft wash the region's plates rest on,
    /// deeper where the carried piece would land.
    private func placeSections(_ measure: Measure, along spring: Spring?) {
        var shown = Set<String>()
        let target = session.drag.flatMap { $0.problem == nil ? $0.target : nil }
        for (id, rect, isTargeted) in Self.sections(of: measure, target: target) {
            shown.insert(id)
            let frame = rect.insetBy(dx: Self.sectionInset, dy: Self.sectionInset)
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
            if spring != nil { section.enter(step: step) }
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
            if case .corner(corner.corner, _) = target { isTargeted = true } else { isTargeted = false }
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
                for: placement.piece, form: placement.form, in: measure.plan, painter: painter, redraws: redraws)
            // While a piece is carried or sized, what each piece draws keeps
            // its size, so nothing in it is laid out again as it moves.
            cell.holdsContent = holds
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
                if spring != nil { cell.enter(step: step) }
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
    /// places it, made once, and drawn again only when what it draws
    /// changes.
    private func cell(
        for piece: LayoutPiece, form: BrowserLayoutPieceForm, in plan: BrowserLayoutPlan, painter: Painter,
        redraws: Bool
    ) -> PieceCell {
        let drawing = Drawing(
            piece: piece, form: form, followsPinnedTabs: piece.kind == .openTabs && plan.followsPinnedTabs(piece))
        if let cell = cells[piece.id] {
            if redraws || drawn[piece.id] != drawing {
                cell.show(painter.piece(piece, form, plan))
                cell.round(Self.plateRadius(of: piece.kind, in: form))
                drawn[piece.id] = drawing
            }
            return cell
        }
        let cell = PieceCell(content: painter.piece(piece, form, plan), plateInset: Self.plateInset)
        cell.round(Self.plateRadius(of: piece.kind, in: form))
        // The Library's badge stands over its button's corner, as the
        // sidebar draws it.
        cell.clipsContent = piece.kind != .library
        cell.direction = layerDirection
        cells[piece.id] = cell
        drawn[piece.id] = drawing
        return cell
    }

    /// The corners of the plate under `kind` in `form`: round the tiles of
    /// the pinned tabs down a side, as far out as the plate holds them in.
    private static func plateRadius(of kind: LayoutPieceKind, in form: BrowserLayoutPieceForm) -> CGFloat {
        guard kind == .pinnedTabs, form == .column else { return BrowserLayoutPlan.plateRadius }
        return BrowserSidebarMetrics.layerCornerRadius() + BrowserLayoutPlan.tileInset - plateInset
    }

    /// The carried piece: over everything, in the shape of the place it
    /// would land, or as it rests across a bar while it would land nowhere,
    /// the place it was picked up from under the pointer.
    private func placeFloating(_ measure: Measure, scene: Scene, painter: Painter) {
        guard let drag = session.drag else {
            caption?.isHidden = true
            return
        }
        let placement = measure.frames.placement(of: drag.piece.id)
        let form = drag.candidate != nil ? placement?.form ?? .bar : .bar
        let cell = cell(for: drag.piece, form: form, in: measure.plan, painter: painter, redraws: false)
        cell.holdsContent = false
        let size =
            drag.candidate != nil ? placement?.frame.size ?? restingSize(of: drag.piece) : restingSize(of: drag.piece)
        let frame = CGRect(origin: origin(of: size, under: session.pointer, grab: drag.grab), size: size)
        cell.layer?.zPosition = Depth.carried
        if cell.superview == nil {
            // Out of the tray: it grows in under the pointer.
            cell.frame = frame
            addSubview(cell)
            cell.enter(step: step)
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
        let width = BrowserLayoutGrid.standard.span(max(1, Int(units)))
        return CGSize(width: min(width, Self.floatingWidest), height: BrowserLayoutPlan.unit)
    }

    private func positionCaption() {
        guard let caption, !caption.isHidden, let id = floating, let cell = cells[id] else { return }
        let frame = cell.frame
        caption.frame = CGRect(x: frame.midX - 200, y: frame.maxY + 8, width: 400, height: Self.captionHeight)
    }

    // MARK: - Actions - Input

    /// Takes presses over a piece, its badge and its handle, and lets every
    /// other press through to the editor beneath.
    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let superview, !isHidden else { return nil }
        return claims(convert(point, from: superview)) ? self : nil
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private func claims(_ point: CGPoint) -> Bool {
        guard let scene, scene.takesChanges, session.drag == nil else { return false }
        if [badgeRect, chipRect].contains(where: { $0?.contains(point) == true }) { return true }
        if handled(at: point) != nil { return true }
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
            session.resize(placement.piece, units: placement.piece.units, grows: !placement.piece.grows)
            return
        }
        if chipRect?.contains(point) == true { return }
        if let placement = handled(at: point) {
            // Sizing a piece picks it.
            session.selected = .piece(placement.piece.id)
            resizing = placement
            snapped = (Int(placement.piece.units), placement.piece.grows)
            placeHandle()
            return
        }
        guard let placement = measure?.frames.placement(at: point) else { return }
        press = Press(id: placement.piece.id, point: point)
    }

    override func mouseDragged(with event: NSEvent) {
        let point = location(of: event)
        if let resizing {
            size(resizing, to: point)
            return
        }
        // Once lifted, the session follows the pointer to the release.
        guard let press, session.drag == nil, let measure,
            hypot(point.x - press.point.x, point.y - press.point.y) >= Self.liftDistance,
            let placement = measure.frames.placement(of: press.id)
        else { return }
        self.press = nil
        setHovered(nil)
        session.lift(
            placement.piece, at: point, pressedAt: press.point,
            aim: BrowserLayoutEditorTargeting(plan: measure.plan, frame: measure.frame, frames: measure.frames))
        session.move(to: point, over: session.target(at: point))
    }

    override func mouseUp(with event: NSEvent) {
        // A press that never lifted its piece picks it.
        if let press, session.drag == nil { session.selected = .piece(press.id) }
        press = nil
        guard resizing != nil else { return }
        resizing = nil
        snapped = nil
        session.endSizing()
        refreshHover()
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

    /// Sizes `placement`'s piece to reach `point` from its leading or top
    /// edge, in whole columns across a row or cells down a rail, and to grow
    /// into what is left once dragged past its largest size or to the end
    /// of its row or column.
    private func size(_ placement: Placement, to point: CGPoint) {
        guard let span = placement.span else { return }
        let isAcross = placement.form.isAcross
        let extent = isAcross ? point.x - placement.frame.minX : point.y - placement.frame.minY
        let (pitch, gap) = (placement.pitch, placement.gap)
        let units = min(max(Int(((extent + gap) / pitch).rounded()), span.minimum), span.maximum)
        let end = isAcross ? placement.reach.maxX : placement.reach.maxY
        let reachesEnd = (isAcross ? point.x : point.y) >= end - BrowserLayoutPlan.unit / 2
        let largest = CGFloat(span.maximum) * pitch - gap
        let grows = span.grows && (extent >= largest + BrowserLayoutPlan.unit / 2 || reachesEnd)
        // Each new size the handle snaps to ticks once under the pointer.
        if let snapped, snapped != (units, grows) {
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        }
        snapped = (units, grows)
        session.size(placement.piece, units: units, grows: grows)
    }

    /// Whether the piece of `placement` takes more than one size where it
    /// stands, which its handle sets.
    private static func resizes(_ placement: Placement) -> Bool {
        guard placement.piece.kind.controlUnits == nil, let span = placement.span else { return false }
        return span.maximum > span.minimum || span.grows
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
        // The piece being sized keeps its handle and chip, which follow its
        // edge as it snaps.
        if resizing != nil {
            placeHandle()
            placeChip()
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
        if let placement = handled(at: point) {
            setHovered(placement.piece.id)
            setGrowHovered(false)
            setHandleHovered(at: point)
            return
        }
        if hovered != nil, badgeRect?.contains(point) == true {
            setGrowHovered(false)
            setHandleHovered(at: point)
            return
        }
        setHovered(measure?.frames.placement(at: point)?.piece.id)
        setGrowHovered(false)
        setHandleHovered(at: point)
    }

    /// Thickens the selected piece's grabber while the pointer is over it.
    private func setHandleHovered(at point: CGPoint) {
        let isOver = grabbedPlacement.map { handled(at: point)?.piece.id == $0.piece.id } ?? false
        guard isOver != isHandleHovered else { return }
        isHandleHovered = isOver
        placeHandle()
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
        placeHandle()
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

    /// The piece whose grabber takes a press at `point`: the selected
    /// piece's first, then that of the piece under the pointer, which
    /// resizes without being picked first.
    private func handled(at point: CGPoint) -> Placement? {
        if let placement = grabbedPlacement, Self.handleRect(of: placement).contains(point) { return placement }
        guard let placement = hoveredPlacement, Self.resizes(placement),
            Self.handleRect(of: placement).contains(point)
        else { return nil }
        return placement
    }

    /// Where `placement`'s grabber takes a press: either side of the line
    /// of the ring round the edge it grows from, along that edge.
    private static func handleRect(of placement: Placement) -> CGRect {
        let frame = placement.frame
        let line = ringLine
        let reach = handleReach
        return placement.form.isAcross
            ? CGRect(x: frame.maxX + line - reach, y: frame.minY, width: 2 * reach, height: frame.height)
            : CGRect(x: frame.minX, y: frame.maxY + line - reach, width: frame.width, height: 2 * reach)
    }

    /// How far past a piece's edge the line of the ring round its plate
    /// runs, where its grabber stands.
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

    /// The piece whose grabber shows: the one being sized, or the selected
    /// one where it takes more than one size.
    private var grabbedPlacement: Placement? {
        guard let id = resizing?.piece.id ?? scene?.selection,
            let placement = measure?.frames.placement(of: id), Self.resizes(placement)
        else { return nil }
        return placement
    }

    /// Draws the grabber on the selected piece's growing edge: on the line
    /// of the ring round its plate, as long as the edge's straight run and
    /// half of each curve allow, up to `grabberLength`.
    private func placeHandle() {
        guard let placement = grabbedPlacement, session.drag == nil else {
            handle.isHidden = true
            return
        }
        let frame = placement.frame
        let isAcross = placement.form.isAcross
        let isHeld = resizing != nil
        let thickness =
            isHeld || isHandleHovered
            ? BrowserLayoutEditorGrabber.hoverThickness : BrowserLayoutEditorGrabber.thickness
        let radius = BrowserLayoutPlan.plateRadius
        let plate = (isAcross ? frame.height : frame.width) - 2 * Self.plateInset
        var length = min(Self.grabberLength, plate - radius)
        let line = Self.ringLine
        var center =
            isAcross ? CGPoint(x: frame.maxX + line, y: frame.midY) : CGPoint(x: frame.midX, y: frame.maxY + line)
        // Below the remove badge on the corner above it.
        if isAcross, hovered == placement.piece.id, let badge = badgeRect {
            let top = max(frame.midY - length / 2, badge.maxY + Self.handleClearance)
            length = min(length, frame.maxY - radius / 2 - top)
            center.y = top + length / 2
        }
        guard length >= Self.grabberLeast else {
            handle.isHidden = true
            return
        }
        let size = isAcross ? CGSize(width: thickness, height: length) : CGSize(width: length, height: thickness)
        handle.frame = CGRect(
            x: center.x - size.width / 2, y: center.y - size.height / 2, width: size.width, height: size.height)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        handle.layer?.cornerRadius = thickness / 2
        // Crest blue while held.
        handle.layer?.backgroundColor =
            NSColor(isHeld ? BrowserLayoutEditorGrabber.held : BrowserLayoutEditorGrabber.rest).cgColor
        CATransaction.commit()
        handle.isHidden = false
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
        guard let placement = grabbedPlacement, session.drag == nil, let span = placement.span else {
            chip?.isHidden = true
            growFrame = nil
            return
        }
        // The piece at its size now, the draft's while its handle is held.
        let content = BrowserLayoutEditorSizeChip(
            units: span.maximum > span.minimum ? Int(placement.piece.units) : nil, canGrow: span.grows,
            grows: placement.piece.grows, isAcross: placement.form.isAcross, isGrowHovered: isGrowHovered,
            placesGrow: { [weak self] in self?.growFrame = $0 })
        if !span.grows { growFrame = nil }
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
        if let rect = growRect { addCursorRect(rect, cursor: .pointingHand) }
        let grabbed = [grabbedPlacement, hoveredPlacement.flatMap { Self.resizes($0) ? $0 : nil }]
        for placement in grabbed.compactMap({ $0 }) {
            addCursorRect(
                Self.handleRect(of: placement), cursor: placement.form.isAcross ? .resizeLeftRight : .resizeUpDown)
        }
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
            !(kind == .widgets && placement.form == .column)
            && (kind != .flexibleSpace || placement.frame.width >= Self.flexiblePlateWidth)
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
