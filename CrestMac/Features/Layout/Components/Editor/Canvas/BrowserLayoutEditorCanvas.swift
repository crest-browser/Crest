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
    typealias CardCell = BrowserLayoutEditorCell<BrowserLayoutEditorCardContent>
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
        static let card: CGFloat = -1
        static let piece: CGFloat = 0
        static let carried: CGFloat = 10
        static let chrome: CGFloat = 20
    }

    /// What draws each cell's content.
    struct Painter {
        /// A piece as it stands in a form where a plan places it.
        let piece: (LayoutPiece, BrowserLayoutPieceForm, BrowserLayoutPlan) -> BrowserLayoutEditorPieceContent
        let card: () -> BrowserLayoutEditorCardContent
        let badge: () -> BrowserLayoutEditorRemoveBadge
        let caption: (LocalizedStringResource?) -> BrowserLayoutEditorProblemCaption
        /// Whether the canvas draws in a dark scheme.
        let isDark: Bool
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
    /// The length and thickness of a size handle's grip, and of the bar
    /// down its middle.
    private static let handleLength: CGFloat = 18
    private static let handleThickness: CGFloat = 8
    private static let gripLength: CGFloat = 10
    private static let gripThickness: CGFloat = 2
    /// The room between a piece and its size chip.
    private static let chipGap: CGFloat = 6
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
    private var cards: [UUID: CardCell] = [:]
    /// Each region's section, by its edge or corner.
    private var sections: [String: SectionCell] = [:]
    private var badge: NSHostingView<BrowserLayoutEditorRemoveBadge>?
    private var caption: NSHostingView<BrowserLayoutEditorProblemCaption>?
    private let handle = NSView()
    private let grip = CALayer()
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
        handle.wantsLayer = true
        handle.layer?.cornerRadius = Self.handleThickness / 2
        handle.layer?.borderWidth = CrestLayout.hairline
        handle.layer?.borderColor = NSColor(CrestBrandPalette.ink.opacity(0.3)).cgColor
        handle.layer?.shadowColor = NSColor.black.cgColor
        handle.layer?.shadowOpacity = 0.25
        handle.layer?.shadowRadius = 2
        handle.layer?.shadowOffset = CGSize(width: 0, height: -1)
        handle.layer?.zPosition = Depth.chrome
        grip.cornerRadius = Self.gripThickness / 2
        handle.layer?.addSublayer(grip)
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
        let redraws = drawnDark != painter.isDark
        drawnDark = painter.isDark
        place(redraws: redraws)
        removeAllToolTips()
        for placement in measure?.frames.placements ?? [] { addToolTip(placement.frame, owner: self, userData: nil) }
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
        placeCards(measure, painter: painter, along: spring)
        placePieces(measure, scene: scene, painter: painter, redraws: redraws, holds: isEditing, along: spring)
        placeFloating(measure, scene: scene, painter: painter)
        refreshHover()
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

    private func placeCards(_ measure: Measure, painter: Painter, along spring: Spring?) {
        // A stack whose first widget is a new piece of the same kind, as a
        // preset makes, keeps its card.
        var spare = Self.spares(
            in: cards.keys.filter { measure.frames.cards[$0] == nil }, kinds: drawn.mapValues(\.piece.kind))
        for id in measure.frames.cards.keys where cards[id] == nil {
            guard let kind = measure.frames.placement(of: id)?.piece.kind, let old = spare.removeValue(forKey: kind)
            else { continue }
            cards[id] = cards.removeValue(forKey: old)
        }
        for (id, rect) in measure.frames.cards {
            if let card = cards[id] {
                card.lie(at: rect, along: spring, step: step)
                continue
            }
            let card = CardCell(content: painter.card())
            card.direction = layerDirection
            card.frame = rect
            card.layer?.zPosition = Depth.card
            addSubview(card)
            cards[id] = card
            if spring != nil { card.enter(step: step) }
        }
        for (id, card) in cards where measure.frames.cards[id] == nil {
            card.leave(step: step)
            cards[id] = nil
        }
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
                cell.lie(at: placement.frame, along: spring, step: step)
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
                drawn[piece.id] = drawing
            }
            return cell
        }
        let cell = PieceCell(content: painter.piece(piece, form, plan), plateInset: Self.plateInset)
        // The Library's badge stands over its button's corner, as the
        // sidebar draws it.
        cell.clipsContent = piece.kind != .library
        cell.direction = layerDirection
        cells[piece.id] = cell
        drawn[piece.id] = drawing
        return cell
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
        if [badgeRect, handleRect, chipRect].contains(where: { $0?.contains(point) == true }) { return true }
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
        if let id = hovered, growRect?.contains(point) == true, let placement = measure?.frames.placement(of: id) {
            session.resize(placement.piece, units: placement.piece.units, grows: !placement.piece.grows)
            return
        }
        if chipRect?.contains(point) == true { return }
        if let id = hovered, handleRect?.contains(point) == true, let placement = measure?.frames.placement(of: id) {
            // Sizing a piece picks it.
            session.selected = .piece(id)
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
        // The badge, handle and chip stand partly or wholly outside their
        // piece.
        if hovered != nil, [badgeRect, handleRect, chipRect].contains(where: { $0?.contains(point) == true }) {
            setGrowHovered(growRect?.contains(point) == true)
            return
        }
        setHovered(measure?.frames.placement(at: point)?.piece.id)
        setGrowHovered(false)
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

    /// Where the hovered piece's size handle takes a press: along the edge
    /// it grows from, across its row or down its column.
    private var handleRect: CGRect? {
        guard let placement = hoveredPlacement, Self.resizes(placement) else { return nil }
        let frame = placement.frame
        let reach = Self.handleReach
        return placement.form.isAcross
            ? CGRect(x: frame.maxX - reach, y: frame.minY, width: 2 * reach, height: frame.height)
            : CGRect(x: frame.minX, y: frame.maxY - reach, width: frame.width, height: 2 * reach)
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

    private func placeHandle() {
        guard let placement = hoveredPlacement, handleRect != nil else {
            handle.isHidden = true
            return
        }
        let frame = placement.frame
        let thickness = Self.handleThickness
        var length = Self.handleLength
        // A bar in the gap beyond the edge the piece grows from, below the
        // remove badge on the corner above it, shorter where a short piece
        // leaves it less room.
        var center =
            placement.form.isAcross
            ? CGPoint(x: frame.maxX + BrowserLayoutPlan.gutter / 2, y: frame.midY)
            : CGPoint(x: frame.midX, y: frame.maxY + BrowserLayoutPlan.gutter / 2)
        if placement.form.isAcross, let badge = badgeRect {
            let top = max(frame.midY - length / 2, badge.maxY + Self.handleClearance)
            length = min(length, frame.maxY - top)
            center.y = top + length / 2
        }
        let size =
            placement.form.isAcross
            ? CGSize(width: thickness, height: length) : CGSize(width: length, height: thickness)
        handle.frame = CGRect(
            x: center.x - size.width / 2, y: center.y - size.height / 2, width: size.width, height: size.height)
        // Paper with a bar of ink, as the editor's badges are paper with a
        // glyph in ink, and the accent while it is held.
        let isHeld = resizing != nil
        handle.layer?.backgroundColor = NSColor(isHeld ? CrestBrandPalette.crestBlue : CrestBrandPalette.paper).cgColor
        grip.backgroundColor = NSColor(isHeld ? CrestBrandPalette.paper : CrestBrandPalette.ink.opacity(0.5)).cgColor
        let bar =
            placement.form.isAcross
            ? CGSize(width: Self.gripThickness, height: Self.gripLength)
            : CGSize(width: Self.gripLength, height: Self.gripThickness)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        grip.frame = CGRect(
            x: (size.width - bar.width) / 2, y: (size.height - bar.height) / 2, width: bar.width, height: bar.height)
        CATransaction.commit()
        handle.isHidden = false
    }

    /// Where the hovered piece's size chip stands: past the side of the piece
    /// that faces the page, below a piece in a bar along the window's top,
    /// above one along its bottom, and beside one down a rail.
    private var chipRect: CGRect? {
        guard hoveredPlacement != nil, let chip, !chip.isHidden else { return nil }
        return chip.frame
    }

    /// Where Grow stands on the hovered piece's chip.
    private var growRect: CGRect? {
        guard let chip = chipRect, let growFrame else { return nil }
        return growFrame.offsetBy(dx: chip.minX, dy: chip.minY)
    }

    private func placeChip() {
        guard let placement = hoveredPlacement, Self.resizes(placement), let span = placement.span else {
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
            origin = CGPoint(
                x: frame.midX - size.width / 2, y: below ? frame.maxY + gap : frame.minY - gap - size.height)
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
        guard let placement = hoveredPlacement else { return }
        if let rect = handleRect {
            addCursorRect(rect, cursor: placement.form.isAcross ? .resizeLeftRight : .resizeUpDown)
        }
        if let rect = growRect { addCursorRect(rect, cursor: .pointingHand) }
    }

    // MARK: - Actions - Colors

    /// Tints `cell` as `placement` rests: on its plate, lifted by the
    /// pointer, picked by the keyboard, or on its stack's card.
    private func tint(_ cell: PieceCell, for placement: Placement, in scene: Scene, animated: Bool) {
        let id = placement.piece.id
        let isSelected = scene.selection == id
        let plated =
            placement.isPlated
            && (placement.piece.kind != .flexibleSpace || placement.frame.width >= Self.flexiblePlateWidth)
        let fill: CGColor =
            plated ? color(hovered == id ? CrestColor.hover : CrestColor.chromeSurface) : NSColor.clear.cgColor
        cell.tint(
            fill, border: isSelected ? 2 : 0, borderColor: isSelected ? color(CrestBrandTheme.accent) : nil,
            animated: animated)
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
