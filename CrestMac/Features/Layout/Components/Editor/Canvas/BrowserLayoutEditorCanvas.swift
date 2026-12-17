import AppKit
import SwiftUI

/// The pieces of the layout editor, drawn and moved by AppKit: each piece a
/// cell on the grid, the piece being carried floating over them, and the
/// slot it would land in held open among them.
///
/// The canvas lays every piece out once per layout and moves them on Core
/// Animation, so carrying a piece follows the pointer at the display's full
/// rate and the pieces making room for it glide on the render server. It
/// takes every press over a piece itself, so a piece answers the pointer as
/// one, and lets every other press through to the editor beneath it.
@MainActor
final class BrowserLayoutEditorCanvas: NSView, NSViewToolTipOwner {
    // MARK: - Types

    typealias PieceCell = BrowserLayoutEditorCell<BrowserLayoutEditorPieceContent>
    typealias CardCell = BrowserLayoutEditorCell<BrowserLayoutEditorCardContent>
    typealias Placement = BrowserLayoutEditorFrames.Placement

    /// What the canvas draws.
    struct Scene {
        let plan: BrowserLayoutPlan
        let frame: BrowserLayoutEditorFrame
        let frames: BrowserLayoutEditorFrames
        /// The layout the frames place, which a change of moves the pieces.
        let rendered: DeviceLayout?
        let drag: BrowserLayoutEditorSession.Drag?
        let selection: UUID?
        let takesChanges: Bool
        let reduceMotion: Bool
    }

    /// What draws each cell's content.
    struct Painter {
        let piece: (LayoutPiece, BrowserLayoutPieceForm) -> BrowserLayoutEditorPieceContent
        let card: () -> BrowserLayoutEditorCardContent
        let badge: () -> BrowserLayoutEditorRemoveBadge
        let caption: (LocalizedStringResource?) -> BrowserLayoutEditorProblemCaption
        /// Whether the canvas draws in a dark scheme.
        let isDark: Bool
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
    /// The length and thickness of a size handle's bar.
    private static let handleLength: CGFloat = 16
    private static let handleThickness: CGFloat = 4
    /// The narrowest flexible space that shows a plate; narrower, it is the
    /// gap it keeps.
    private static let flexiblePlateWidth: CGFloat = 24
    /// The caption's height under the carried piece.
    private static let captionHeight: CGFloat = 26

    // MARK: - Variables

    let session: BrowserLayoutEditorSession
    private var scene: Scene?
    private var painter: Painter?
    private var cells: [UUID: PieceCell] = [:]
    /// What each cell draws, so a cell redraws only when that changes.
    private var drawn: [UUID: (piece: LayoutPiece, form: BrowserLayoutPieceForm)] = [:]
    private var cards: [UUID: CardCell] = [:]
    /// The slot the carried piece would land in.
    private let slot = BrowserLayoutEditorCell(content: Color.clear)
    private var badge: NSHostingView<BrowserLayoutEditorRemoveBadge>?
    private var caption: NSHostingView<BrowserLayoutEditorProblemCaption>?
    private let handle = NSView()
    /// The piece carried, or settling where it was put down.
    private var floating: UUID?
    private var hovered: UUID?
    private var press: Press?
    /// The piece whose size its handle is dragging.
    private var resizing: Placement?
    /// The revision each cell last drew at, so a kept change redraws them.
    private var drawnRevision: Int64?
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
        slot.isHidden = true
        addSubview(slot)
        handle.wantsLayer = true
        handle.layer?.cornerRadius = Self.handleThickness / 2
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
    }

    // MARK: - Actions - Updating

    /// Draws `scene`: each piece where its frames put it, gliding there from
    /// where it showed when the layout changed, and the carried piece in the
    /// shape of where it would land.
    func update(_ scene: Scene, painter: Painter) {
        let previous = self.scene
        self.scene = scene
        self.painter = painter
        appearance = NSAppearance(named: painter.isDark ? .darkAqua : .aqua)
        session.frames = scene.frames
        session.follower = { [weak self] point in self?.follow(point) }
        let revision = session.shown?.revision
        let redraws = drawnRevision != revision
        drawnRevision = revision
        // The pieces glide when the layout changes, and stand at once when
        // only the window or a side's width does.
        let moves = previous.map { $0.rendered != scene.rendered || $0.drag?.target != scene.drag?.target } ?? false
        let isDragging = scene.drag != nil || previous?.drag != nil
        let spring: Spring? =
            scene.reduceMotion || !moves
            ? nil : isDragging ? CrestMotion.dragReorderSpring : CrestMotion.collectionSpring
        placeCards(scene, painter: painter, along: spring)
        placePieces(scene, painter: painter, redraws: redraws, along: spring)
        placeFloating(scene, painter: painter)
        placeSlot(scene, along: spring)
        refreshHover()
        removeAllToolTips()
        for placement in scene.frames.placements { addToolTip(placement.frame, owner: self, userData: nil) }
    }

    private func placeCards(_ scene: Scene, painter: Painter, along spring: Spring?) {
        for (id, rect) in scene.frames.cards {
            if let card = cards[id] {
                card.lie(at: rect, along: spring, step: step)
                continue
            }
            let card = CardCell(content: painter.card())
            card.direction = layerDirection
            card.frame = rect
            addSubview(card, positioned: .below, relativeTo: nil)
            cards[id] = card
            if spring != nil { card.enter(step: step) }
        }
        for (id, card) in cards where scene.frames.cards[id] == nil {
            card.leave(step: step)
            cards[id] = nil
        }
    }

    private func placePieces(_ scene: Scene, painter: Painter, redraws: Bool, along spring: Spring?) {
        let carried = scene.drag?.piece.id
        var shown = Set<UUID>()
        for placement in scene.frames.placements {
            let id = placement.piece.id
            shown.insert(id)
            let cell = cell(for: placement.piece, form: placement.form, painter: painter, redraws: redraws)
            guard id != carried else { continue }
            if floating == id {
                // Put down: it settles from where it floats into its place.
                floating = nil
                cell.elevate(false)
                cell.lie(
                    at: placement.frame, along: scene.reduceMotion ? nil : CrestMotion.dragReorderSpring, step: step)
            } else if cell.superview == nil {
                cell.frame = placement.frame
                addSubview(cell, positioned: .below, relativeTo: slot)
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

    /// The cell that draws `piece` as it stands in `form`, made once, and
    /// drawn again only when what it draws changes.
    private func cell(for piece: LayoutPiece, form: BrowserLayoutPieceForm, painter: Painter, redraws: Bool)
        -> PieceCell
    {
        if let cell = cells[piece.id] {
            if redraws || drawn[piece.id]?.piece != piece || drawn[piece.id]?.form != form {
                cell.show(painter.piece(piece, form))
                drawn[piece.id] = (piece, form)
            }
            return cell
        }
        let cell = PieceCell(content: painter.piece(piece, form))
        cell.direction = layerDirection
        cells[piece.id] = cell
        drawn[piece.id] = (piece, form)
        return cell
    }

    /// The carried piece: over everything, in the shape of the slot it
    /// would land in, or as it rests across a bar while it would land
    /// nowhere, the place it was picked up from under the pointer.
    private func placeFloating(_ scene: Scene, painter: Painter) {
        guard let drag = scene.drag else {
            caption?.isHidden = true
            return
        }
        let placement = scene.frames.placement(of: drag.piece.id)
        let form = drag.candidate != nil ? placement?.form ?? .bar : .bar
        let cell = cell(for: drag.piece, form: form, painter: painter, redraws: false)
        let size =
            drag.candidate != nil ? placement?.frame.size ?? restingSize(of: drag.piece) : restingSize(of: drag.piece)
        let frame = CGRect(origin: origin(of: size, under: session.pointer, grab: drag.grab), size: size)
        if cell.superview == nil {
            // Out of the tray: it grows in under the pointer.
            cell.frame = frame
            addSubview(cell)
            cell.enter(step: step)
        } else {
            addSubview(cell, positioned: .above, relativeTo: nil)
            if floating != drag.piece.id || cell.frame.size != size {
                cell.lie(at: frame, along: scene.reduceMotion ? nil : CrestMotion.dragReorderSpring, step: step)
            }
        }
        floating = drag.piece.id
        cell.elevate(true)
        let problem = drag.target == nil ? nil : drag.problem
        cell.tint(
            color(CrestBrandTheme.flyout), border: problem == nil ? CrestLayout.hairline : 1.5,
            borderColor: color(problem == nil ? CrestColor.subtleBorder : CrestColor.danger), animated: true)
        placeCaption(problem?.message, painter: painter)
    }

    /// The slot the carried piece leaves open where it would land, or where
    /// it stood while it would land nowhere.
    private func placeSlot(_ scene: Scene, along spring: Spring?) {
        guard let drag = scene.drag, let placement = scene.frames.placement(of: drag.piece.id) else {
            slot.isHidden = true
            return
        }
        if slot.isHidden {
            slot.isHidden = false
            slot.lie(at: placement.frame, along: nil, step: step)
        } else {
            slot.lie(at: placement.frame, along: spring, step: step)
        }
        slot.direction = layerDirection
        slot.tint(color(.primary.opacity(CrestOpacity.dropSlot)), animated: false)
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
        return CGSize(
            width: min(BrowserLayoutPlan.span(max(1, Int(units))), Self.floatingWidest), height: BrowserLayoutPlan.unit)
    }

    private func positionCaption() {
        guard let caption, !caption.isHidden, let id = floating, let cell = cells[id] else { return }
        let frame = cell.frame
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        caption.frame = CGRect(x: frame.midX - 200, y: frame.maxY + 8, width: 400, height: Self.captionHeight)
        CATransaction.commit()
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
        if badgeRect?.contains(point) == true || handleRect?.contains(point) == true { return true }
        return scene.frames.placement(at: point) != nil
    }

    override func mouseDown(with event: NSEvent) {
        let point = location(of: event)
        press = nil
        guard let scene, scene.takesChanges, session.drag == nil else { return }
        // A press with no move before it rests on what it presses.
        updateHover(at: point)
        if let id = hovered, badgeRect?.contains(point) == true, let placement = scene.frames.placement(of: id) {
            session.remove(placement.piece)
            return
        }
        if let id = hovered, handleRect?.contains(point) == true, let placement = scene.frames.placement(of: id) {
            resizing = placement
            handle.isHidden = true
            return
        }
        guard let placement = scene.frames.placement(at: point) else { return }
        press = Press(id: placement.piece.id, point: point)
    }

    override func mouseDragged(with event: NSEvent) {
        let point = location(of: event)
        if let resizing {
            size(resizing, to: point)
            return
        }
        // Once lifted, the session follows the pointer to the release.
        guard let press, session.drag == nil, let scene,
            hypot(point.x - press.point.x, point.y - press.point.y) >= Self.liftDistance,
            let placement = scene.frames.placement(of: press.id)
        else { return }
        self.press = nil
        setHovered(nil)
        session.lift(
            placement.piece, at: point, pressedAt: press.point,
            aim: BrowserLayoutEditorTargeting(plan: scene.plan, frame: scene.frame, frames: scene.frames))
        session.move(to: point, over: session.target(at: point))
    }

    override func mouseUp(with event: NSEvent) {
        press = nil
        guard resizing != nil else { return }
        resizing = nil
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

    /// The piece's sizes, and Remove, on a secondary click.
    override func menu(for event: NSEvent) -> NSMenu? {
        guard let scene, scene.takesChanges, session.drag == nil,
            let placement = scene.frames.placement(at: location(of: event))
        else { return nil }
        return BrowserLayoutEditorPieceMenu(placement: placement, session: session)
    }

    func view(
        _ view: NSView, stringForToolTip tag: NSView.ToolTipTag, point: NSPoint, userData data: UnsafeMutableRawPointer?
    ) -> String {
        guard let placement = scene?.frames.placement(at: point) else { return "" }
        return String(localized: placement.piece.kind.title)
    }

    private func location(of event: NSEvent) -> CGPoint {
        convert(event.locationInWindow, from: nil)
    }

    // MARK: - Actions - Sizing

    /// Sizes `placement`'s piece to reach `point` from its leading or top
    /// edge, in whole cells, and to grow into what is left once dragged past
    /// its largest size or to the end of its row or column.
    private func size(_ placement: Placement, to point: CGPoint) {
        guard let span = placement.span else { return }
        let isAcross = placement.form.isAcross
        let extent = isAcross ? point.x - placement.frame.minX : point.y - placement.frame.minY
        let cell = BrowserLayoutPlan.unit + BrowserLayoutPlan.gutter
        let units = min(max(Int(((extent + BrowserLayoutPlan.gutter) / cell).rounded()), span.minimum), span.maximum)
        let end = isAcross ? placement.reach.maxX : placement.reach.maxY
        let reachesEnd = (isAcross ? point.x : point.y) >= end - BrowserLayoutPlan.unit / 2
        let grows =
            span.grows
            && (extent >= BrowserLayoutPlan.span(span.maximum) + BrowserLayoutPlan.unit / 2 || reachesEnd)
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
        guard let scene, scene.takesChanges, session.drag == nil, resizing == nil else {
            setHovered(nil)
            return
        }
        // The badge and handle stand partly outside their piece.
        if hovered != nil, badgeRect?.contains(point) == true || handleRect?.contains(point) == true { return }
        setHovered(scene.frames.placement(at: point)?.piece.id)
    }

    private func setHovered(_ id: UUID?) {
        let changed = id != hovered
        hovered = id
        if changed, let scene {
            for placement in scene.frames.placements {
                if let cell = cells[placement.piece.id], placement.piece.id != floating {
                    tint(cell, for: placement, in: scene, animated: true)
                }
            }
        }
        placeBadge()
        placeHandle()
        if changed { window?.invalidateCursorRects(for: self) }
    }

    private var hoveredPlacement: Placement? {
        hovered.flatMap { scene?.frames.placement(of: $0) }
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
            addSubview(badge)
            self.badge = badge
        }
        guard let badge else { return }
        badge.rootView = painter.badge()
        addSubview(badge, positioned: .above, relativeTo: nil)
        badge.frame = rect
        badge.isHidden = false
    }

    private func placeHandle() {
        guard let placement = hoveredPlacement, handleRect != nil, resizing == nil else {
            handle.isHidden = true
            return
        }
        let frame = placement.frame
        let (length, thickness) = (Self.handleLength, Self.handleThickness)
        // A bar in the gap beyond the edge the piece grows from.
        let center =
            placement.form.isAcross
            ? CGPoint(x: frame.maxX + BrowserLayoutPlan.gutter / 2, y: frame.midY)
            : CGPoint(x: frame.midX, y: frame.maxY + BrowserLayoutPlan.gutter / 2)
        let size =
            placement.form.isAcross
            ? CGSize(width: thickness, height: length) : CGSize(width: length, height: thickness)
        handle.frame = CGRect(
            x: center.x - size.width / 2, y: center.y - size.height / 2, width: size.width, height: size.height)
        handle.layer?.backgroundColor = color(.primary.opacity(0.45))
        addSubview(handle, positioned: .above, relativeTo: nil)
        handle.isHidden = false
    }

    override func resetCursorRects() {
        guard let rect = handleRect, let placement = hoveredPlacement else { return }
        addCursorRect(rect, cursor: placement.form.isAcross ? .resizeLeftRight : .resizeUpDown)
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
