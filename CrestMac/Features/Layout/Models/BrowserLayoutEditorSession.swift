import AppKit
import SwiftUI

/// One window's layout editing, which lasts while the editor shows: the piece
/// being dragged and where it would land, where each piece was last drawn,
/// and the window's own undo history.
///
/// Every change is a whole candidate layout the core checks and keeps, at the
/// revision this session last read, so an edit from another window, the
/// Layout menu or Settings is never overwritten: once the layout changes
/// elsewhere, the session drops its drag and its history and starts over from
/// the new layout. The core owns what is legal; the session only proposes.
@MainActor
@Observable
final class BrowserLayoutEditorSession {
    // MARK: - Static Variables

    /// How many changes Undo goes back through.
    private static let historyLimit = 50

    // MARK: - Types

    /// Where a dragged piece would land.
    typealias Target = LayoutTarget

    /// What the editor has picked, whose settings its column shows.
    enum Selection: Equatable {
        /// A piece, which the keyboard moves and Delete takes out.
        case piece(UUID)
        /// The side or bar along an edge.
        case region(LayoutEdge)
        /// A corner where a side and a bar meet.
        case corner(LayoutCorner)
    }

    /// The piece being dragged, and where it would land now.
    struct Drag: Equatable {
        let piece: LayoutPiece
        /// The revision the piece was picked up from; the drag ends if the
        /// layout changes elsewhere while it moves.
        let revision: Int64
        /// Where the press that picked the piece up began, which names that
        /// press until it is released.
        let press: CGPoint
        /// Where in the piece it was picked up, which stays under the
        /// pointer as the piece takes the shape of where it would land.
        let grab: UnitPoint
        var target: Target?
        /// The layout with the piece where it would land, when the core
        /// keeps it.
        var candidate: DeviceLayout?
        /// What the core says against landing there.
        var problem: LayoutProblem?

        /// What the editor's handles show of the drag.
        var status: Status {
            Status(piece: piece, target: target, isRefused: problem != nil)
        }
    }

    /// What the editor's handles, grips and tray show of a drag: the piece
    /// carried, where it would land, and whether the core refuses it there.
    /// Only a change of these redraws them, never a move of the pointer.
    struct Status: Equatable {
        let piece: LayoutPiece
        let target: Target?
        let isRefused: Bool

        /// Whether the carried piece would land at `target`, where the core
        /// keeps it.
        func lands(at target: Target) -> Bool {
            !isRefused && self.target == target
        }
    }

    // MARK: - Variables

    /// The piece carried. The editor's canvas follows it itself, so
    /// carrying a piece lays nothing out in SwiftUI until it lands.
    @ObservationIgnored private(set) var drag: Drag? {
        didSet {
            let status = drag?.status
            if self.status != status { self.status = status }
        }
    }
    /// What the editor's handles show of the drag, which they alone redraw
    /// for.
    private(set) var status: Status?
    /// The layout with a piece at the size its handle is dragged to, while
    /// the core keeps it there. The canvas draws it itself.
    @ObservationIgnored private(set) var sizing: DeviceLayout?
    /// The layout with a region as its grabber drags it: a closed one
    /// opened, a bar given another row or giving one up, or a side turned
    /// from a rail to a wide side or back, which the editor draws in full,
    /// the page making room for it.
    private(set) var opening: DeviceLayout?
    /// What the editor has picked: a piece, a side or bar, or a corner.
    var selected: Selection?
    /// The piece picked, by a click or the keyboard, which the arrow keys
    /// move and Delete takes out.
    var selection: UUID? {
        get {
            guard case .piece(let id) = selected else { return nil }
            return id
        }
        set { selected = newValue.map(Selection.piece) }
    }
    /// What the core last refused, shown until the next change.
    private(set) var message: String?
    private var undoStack: [DeviceLayout] = []
    private var redoStack: [DeviceLayout] = []
    /// The revision this session last read, which every change it sends
    /// expects.
    private var revision: Int64?
    /// The press whose drag was cancelled while its button is still down,
    /// by Escape or a change made elsewhere, so moving on doesn't pick the
    /// piece up again until it is released. A new press starts afresh.
    private var cancelledPress: CGPoint?
    /// Where the editor last drew each piece and row.
    @ObservationIgnored var frames = BrowserLayoutEditorFrames()
    /// The layout and the editor's frame the editor last drew, which a
    /// piece lifted out of the tray aims by.
    @ObservationIgnored var drawn: (plan: BrowserLayoutPlan, frame: BrowserLayoutEditorFrame)?
    /// Where the pointer carrying the piece is, which the editor follows
    /// itself, so carrying it lays nothing out again until it would land
    /// somewhere else.
    @ObservationIgnored private(set) var pointer: CGPoint = .zero
    /// Hears each move of the carried piece's pointer.
    @ObservationIgnored var follower: ((CGPoint) -> Void)?
    /// Hears each change of the layout the canvas draws while a piece is
    /// carried or sized: another landing place, a size, the drag's end.
    @ObservationIgnored var drafter: (() -> Void)?
    /// Shakes the pieces it is given where the canvas shows them.
    @ObservationIgnored var shaker: (([UUID]) -> Void)?
    /// The layout as the editor drew it when the drag began, which the drag
    /// aims by, so the room the pieces make for it never moves its aim.
    @ObservationIgnored private var aim: BrowserLayoutEditorTargeting?
    /// Where the editor's top leading corner stands in its window.
    @ObservationIgnored var origin: CGPoint = .zero
    /// Follows the pointer while a piece is carried. The view a drag began
    /// in goes once the piece moves to another region, and its gesture with
    /// it, so the session follows the pointer to the release itself.
    @ObservationIgnored private var pointerMonitor: Any?
    @ObservationIgnored private weak var followedWindow: NSWindow?
    @ObservationIgnored private let core: CrestCore

    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }

    /// The layout every window wears now.
    var shown: DeviceLayout? {
        core.state.deviceLayout
    }

    /// The layout the editor's canvas draws: while a piece is dragged, with
    /// the piece where it would land, so the pieces around it make room for
    /// it, and while one is sized, at that size.
    var rendered: DeviceLayout? {
        drag?.candidate ?? sizing ?? opening ?? shown
    }

    /// Whether the shown layout takes changes.
    var takesChanges: Bool {
        shown.map(Self.takesChanges) ?? false
    }

    // MARK: - Initializers

    /// A session editing the layout `core` keeps.
    init(core: CrestCore) {
        self.core = core
        revision = core.state.deviceLayout?.revision
    }

    // MARK: - Actions - Following

    /// Whether `layout` takes changes: not when a later build wrote it, nor
    /// once it reached its last revision, where the core keeps it as it is.
    static func takesChanges(_ layout: DeviceLayout) -> Bool {
        !layout.isReadOnly && layout.revision < DeviceLayout.maximumRevision
    }

    /// Takes in a change made elsewhere: another window's editor, the Layout
    /// menu or Settings. The drag ends and Undo starts over, since its steps
    /// were made over a layout that no longer stands.
    func follow() {
        guard let shown, shown.revision != revision else { return }
        revision = shown.revision
        cancelDrag()
        cancelSizing()
        cancelOpening()
        guard !undoStack.isEmpty || !redoStack.isEmpty else { return }
        undoStack = []
        redoStack = []
        message = String(localized: "The layout changed in another window, so Undo starts over.")
    }

    // MARK: - Actions - Dragging

    /// Picks `piece` up at `location`, in the press that began at `press`,
    /// to aim by `aim`.
    func lift(
        _ piece: LayoutPiece, at location: CGPoint, pressedAt press: CGPoint, aim: BrowserLayoutEditorTargeting
    ) {
        follow()
        guard cancelledPress != press, drag?.piece.id != piece.id, let revision else { return }
        cancelledPress = nil
        message = nil
        selection = nil
        sizing = nil
        self.aim = aim
        pointer = location
        let stood = frames.pieces[piece.id] ?? heldFrame(of: piece.id, aim: aim)
        let grab = stood.map {
            UnitPoint(
                x: min(max((press.x - $0.minX) / max($0.width, 1), 0), 1),
                y: min(max((press.y - $0.minY) / max($0.height, 1), 0), 1))
        }
        drag = Drag(piece: piece, revision: revision, press: press, grab: grab ?? .center)
        followPointer()
        drafter?()
    }

    /// Where the dragged piece would land at `point`, aimed by the layout as
    /// it stood when the drag began.
    func target(at point: CGPoint) -> Target? {
        guard let shown, let aim else { return nil }
        return aim.target(at: point, base: shown, dragged: drag?.piece)
    }

    /// Moves the dragged piece to `location`, over `target`. Only another
    /// target changes the layout the editor draws.
    func move(to location: CGPoint, over target: Target?) {
        guard var drag, let shown else { return }
        guard shown.revision == drag.revision else {
            follow()
            return
        }
        pointer = location
        if drag.target != target {
            drag.target = target
            let candidate = target.map {
                editing(
                    .moveLayoutPiece(MoveLayoutPiece(piece: drag.piece, target: $0)),
                    in: namingHeld(in: shown, for: drag.piece, target: $0))
            }
            drag.problem = candidate.flatMap(problem(in:))
            drag.candidate = drag.problem == nil ? candidate : nil
            self.drag = drag
            drafter?()
        }
        follower?(location)
    }

    /// Puts the dragged piece down where it would land, if the core keeps it
    /// there.
    func drop() {
        guard let drag else { return }
        self.drag = nil
        aim = nil
        if let candidate = drag.candidate, candidate != shown {
            send(ReviseDeviceLayout(layout: candidate, expectedRevision: drag.revision))
        } else if let problem = drag.problem {
            message = String(localized: problem.message)
        }
        // The core keeps the change at once, so the canvas settles the piece
        // where it now stands.
        drafter?()
    }

    /// The pointer let go: the drag lands at `location`, over `target`,
    /// unless it was cancelled while the button was down, and the piece
    /// settles into its slot.
    func release(at location: CGPoint, over target: Target?) {
        stopFollowingPointer()
        guard drag != nil else {
            cancelledPress = nil
            return
        }
        move(to: location, over: target)
        drop()
    }

    /// Where the address field `aim` aims by draws the button `id`, which
    /// a drag lifts out of the field.
    private func heldFrame(of id: UUID, aim: BrowserLayoutEditorTargeting) -> CGRect? {
        for field in aim.frames.placements {
            if let held = aim.frames.heldButtons(of: field, in: aim.plan).first(where: { $0.held.id == id }) {
                return held.frame
            }
        }
        return nil
    }

    /// `layout` with each address field a drag takes `piece` out of or puts
    /// it into naming the buttons it holds, as today's field holds them,
    /// so the core moves the button the field shows and keeps the others.
    private func namingHeld(in layout: DeviceLayout, for piece: LayoutPiece, target: Target) -> DeviceLayout {
        let plan = BrowserLayoutPlan(editing: layout)
        let fields = (layout.regions.flatMap(\.items) + layout.corners.flatMap(\.items))
            .flatMap(BrowserLayoutPlan.pieces(in:))
            .filter { $0.kind.holdsButtons && $0.holds == nil }
        return fields.reduce(layout) { named, field in
            let held = plan.heldButtons(of: field)
            guard field.id == target.field || held.contains(where: { $0.id == piece.id }) else { return named }
            return editing(.resizeLayoutPiece(ResizeLayoutPiece(piece: field.holding(held))), in: named)
        }
    }

    // MARK: - Actions - Pointer

    private func followPointer() {
        followedWindow = NSApp.currentEvent?.window ?? NSApp.keyWindow
        guard pointerMonitor == nil else { return }
        pointerMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDragged, .leftMouseUp]) {
            [weak self] event in
            MainActor.assumeIsolated {
                guard let self, self.drag != nil, let point = self.point(of: event) else { return }
                if event.type == .leftMouseUp {
                    self.release(at: point, over: self.target(at: point))
                } else {
                    self.move(to: point, over: self.target(at: point))
                }
            }
            return event
        }
    }

    private func stopFollowingPointer() {
        if let pointerMonitor { NSEvent.removeMonitor(pointerMonitor) }
        pointerMonitor = nil
        followedWindow = nil
    }

    /// Where `event` happened in the editor, if in its window.
    private func point(of event: NSEvent) -> CGPoint? {
        guard let window = event.window, window === followedWindow else { return nil }
        return point(event.locationInWindow, in: window)
    }

    /// Where `location`, in `window`'s own coordinates, stands in the editor
    /// that window shows.
    func point(_ location: CGPoint, in window: NSWindow) -> CGPoint? {
        guard let view = window.contentView else { return nil }
        let point = view.convert(location, from: nil)
        let y = view.isFlipped ? point.y : view.bounds.height - point.y
        return CGPoint(x: point.x - origin.x, y: y - origin.y)
    }

    /// Ends the drag where it began, as Escape does. A drag cancelled with
    /// the button still down stays cancelled until it is released.
    func cancelDrag() {
        stopFollowingPointer()
        guard let drag else { return }
        self.drag = nil
        aim = nil
        cancelledPress = drag.press
        drafter?()
    }

    // MARK: - Actions - Sizing

    /// Shows `piece` at the size it now has, in its run and across its side,
    /// while its handle is dragged, where the core keeps it so.
    func size(_ piece: LayoutPiece) {
        guard let shown, drag == nil else { return }
        let candidate = editing(.resizeLayoutPiece(ResizeLayoutPiece(piece: piece)), in: shown)
        guard problem(in: candidate) == nil else { return }
        let draft = candidate == shown ? nil : candidate
        guard sizing != draft else { return }
        sizing = draft
        drafter?()
    }

    /// Shows `piece` and `other` splitting the room they share by
    /// `weights` while the line between them is dragged, which `endSizing`
    /// keeps.
    func draftShare(_ piece: LayoutPiece, with other: LayoutPiece, weights: (Int, Int)) {
        guard let shown, drag == nil else { return }
        let candidate = editing(
            .shareLayoutRoom(ShareLayoutRoom(piece: piece, weight: weights.0, other: other, otherWeight: weights.1)),
            in: shown)
        let draft = candidate == shown ? nil : candidate
        guard sizing != draft else { return }
        sizing = draft
        drafter?()
    }

    /// Keeps the size the handle was let go at, as a change Undo takes back.
    func endSizing() {
        guard let sizing else { return }
        self.sizing = nil
        commit(sizing)
        drafter?()
    }

    /// Puts the piece back at the size it had before its handle moved.
    func cancelSizing() {
        guard sizing != nil else { return }
        sizing = nil
        drafter?()
    }

    // MARK: - Actions - Opening

    /// Shows the closed side along `edge` open, holding nothing yet, as room
    /// to drop pieces in, while its grip is dragged inward far enough, or
    /// closed again when it is not.
    func draftOpening(_ edge: LayoutEdge, isOpen: Bool) {
        guard let shown, drag == nil, sizing == nil, isOpen != (opening != nil) else { return }
        guard isOpen else {
            opening = nil
            drafter?()
            return
        }
        let candidate = editing(
            .openLayoutEdge(OpenLayoutEdge(edge: edge, extent: Double(LayoutEdge.standardSideWidth))), in: shown)
        if let problem = problem(in: candidate) {
            message = String(localized: problem.message)
            return
        }
        opening = candidate
        drafter?()
    }

    /// Keeps the side its grip opened, `extent` wide, as a change Undo
    /// takes back.
    func endOpening(_ edge: LayoutEdge, extent: Double) {
        guard opening != nil, let shown else { return }
        opening = nil
        commit(
            editing(
                .openLayoutEdge(OpenLayoutEdge(edge: edge, extent: BrowserLayoutEdit.settledWidth(extent))), in: shown))
        drafter?()
    }

    /// Opens the closed region along `edge` at its standard depth, as a
    /// click on its grip does.
    func open(_ edge: LayoutEdge) {
        guard let shown, drag == nil else { return }
        let candidate = editing(
            .openLayoutEdge(OpenLayoutEdge(edge: edge, extent: Double(LayoutEdge.standardSideWidth))), in: shown)
        if let problem = problem(in: candidate) {
            message = String(localized: problem.message)
            return
        }
        commit(candidate)
    }

    /// Shows the bar along `edge` `rows` rows tall, or closed at none, while
    /// its grabber or its closed edge's grip is dragged: a new row holds
    /// nothing yet, and only rows of nothing or Flexible Spaces go. As it is
    /// when `rows` is what it has.
    func draftRows(of edge: LayoutEdge, _ rows: Int) {
        guard let shown, drag == nil, sizing == nil else { return }
        let candidate = editing(.setLayoutBarRows(SetLayoutBarRows(edge: edge, rows: rows)), in: shown)
        let draft = candidate == shown ? nil : candidate
        guard draft != opening else { return }
        if let draft, let problem = problem(in: draft) {
            message = String(localized: problem.message)
            return
        }
        opening = draft
        drafter?()
    }

    /// Sets the bar along `edge` `rows` rows tall, from its settings, as a
    /// change Undo takes back: it keeps a row for each that holds pieces.
    func setRows(of edge: LayoutEdge, _ rows: Int) {
        guard let shown else { return }
        let candidate = editing(.setLayoutBarRows(SetLayoutBarRows(edge: edge, rows: rows)), in: shown)
        guard candidate != shown else { return }
        if let problem = problem(in: candidate) {
            message = String(localized: problem.message)
            return
        }
        commit(candidate)
    }

    /// Has the piece `id` in a two-row bar take both its rows, or its own
    /// row again, as a change Undo takes back.
    func setSpansRows(of id: UUID, _ spans: Bool) {
        guard let shown else { return }
        let candidate = editing(.spanLayoutBarRows(SpanLayoutBarRows(id: id, spans: spans)), in: shown)
        guard candidate != shown else { return }
        if let problem = problem(in: candidate) {
            message = String(localized: problem.message)
            return
        }
        commit(candidate)
    }

    /// Keeps the rows a bar's grabber, or its grip, was let go at, as a
    /// change Undo takes back.
    func endRows() {
        guard let opening else { return }
        self.opening = nil
        commit(opening)
        drafter?()
    }

    /// Says a drag on the bar along `edge` met the rows its pieces keep:
    /// they shake, and the trackpad taps.
    func barHitFloor(_ edge: LayoutEdge) {
        guard let shown else { return }
        shaker?(BrowserLayoutEdit.keptPieces(of: edge, in: shown))
        NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
    }

    /// Closes the region a grip's drag was opening, leaving the layout as
    /// it was.
    func cancelOpening() {
        guard opening != nil else { return }
        opening = nil
        drafter?()
    }

    // MARK: - Actions - Side Widths

    /// Whether the side along `edge` may stand as a rail: not where a piece
    /// down it has no rail form, such as the window's buttons.
    func allowsRail(_ edge: LayoutEdge) -> Bool {
        guard let shown else { return false }
        if BrowserLayoutEdit.isRail(edge, in: shown) { return true }
        let rail = editing(
            .setLayoutSideWidth(SetLayoutSideWidth(edge: edge, extent: Double(LayoutEdge.railMinimumWidth))), in: shown)
        return problem(in: rail) == nil
    }

    /// Shows the side along `edge` `extent` wide while its handle is dragged:
    /// as a rail or a wide side where that turns it from the one to the
    /// other, its pieces taking the other form, or as it is.
    func draftExtent(of edge: LayoutEdge, _ extent: Double) {
        guard let shown, drag == nil, sizing == nil else { return }
        let isRail = extent <= Double(LayoutEdge.railMaximumWidth)
        let draft =
            isRail == BrowserLayoutEdit.isRail(edge, in: shown)
            ? nil : editing(.setLayoutSideWidth(SetLayoutSideWidth(edge: edge, extent: extent)), in: shown)
        guard draft != opening else { return }
        if let draft, let problem = problem(in: draft) {
            message = String(localized: problem.message)
            return
        }
        opening = draft
        drafter?()
    }

    /// Lets go of the form a side's dragged handle drew it in, once the
    /// width it was let go at is kept, or the drag ends without one.
    func endExtent() {
        guard opening != nil else { return }
        opening = nil
        drafter?()
    }

    /// Says a drag on the side along `edge` met the narrowest a wide side
    /// stands, where a piece down it has no rail form: those pieces shake,
    /// and the trackpad taps.
    func sideHitFloor(_ edge: LayoutEdge) {
        guard let shown else { return }
        shaker?(BrowserLayoutEdit.wideOnlyPieces(of: edge, in: shown))
        NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
    }

    // MARK: - Actions - Keyboard

    /// Picks the piece after the picked one in reading order, or before it
    /// when `backwards`, coming round at the ends.
    func selectNext(backwards: Bool = false) {
        guard let shown else { return }
        let ids = BrowserLayoutEdit.readingOrder(of: shown).map(\.id)
        guard !ids.isEmpty else { return }
        let next =
            selection.flatMap { ids.firstIndex(of: $0) }.map { (backwards ? $0 - 1 + ids.count : $0 + 1) % ids.count }
            ?? (backwards ? ids.count - 1 : 0)
        selection = ids[next]
    }

    /// Moves the picked piece one place along the run it stands in, toward
    /// its start when `backwards`, when the run lies across and `isAcross`
    /// says so, or down and it doesn't.
    func stepSelection(backwards: Bool, isAcross: Bool) {
        guard let selection, let shown, let place = BrowserLayoutEdit.place(of: selection, in: shown),
            place.isAcross == isAcross
        else { return }
        step(place, backwards: backwards)
    }

    /// Moves `piece` one place along the run it stands in, toward its start
    /// when `backwards`, where the core keeps it there.
    func step(_ piece: LayoutPiece, backwards: Bool) {
        guard let shown, let place = BrowserLayoutEdit.place(of: piece.id, in: shown) else { return }
        step(place, backwards: backwards)
    }

    /// Takes the picked piece out where the core lets it go, and picks the
    /// one after it.
    func removeSelection() {
        guard let selection, let shown, let place = BrowserLayoutEdit.place(of: selection, in: shown),
            !place.piece.kind.isRequired
        else { return }
        let candidate = editing(.removeLayoutPiece(RemoveLayoutPiece(id: selection)), in: shown)
        if let problem = problem(in: candidate) {
            message = String(localized: problem.message)
            return
        }
        selectNext()
        if self.selection == selection { self.selection = nil }
        commit(candidate)
    }

    private func step(_ place: BrowserLayoutEdit.Place, backwards: Bool) {
        guard let shown else { return }
        let index = place.index + (backwards ? -1 : 1)
        guard (0..<place.count).contains(index) else { return }
        let candidate = editing(.moveLayoutPiece(MoveLayoutPiece(piece: place.piece, target: place.target(index))), in: shown)
        if let problem = problem(in: candidate) {
            message = String(localized: problem.message)
            return
        }
        commit(candidate)
    }

    // MARK: - Actions - Changes

    /// Takes `piece` out of the layout.
    func remove(_ piece: LayoutPiece) {
        guard let shown else { return }
        commit(editing(.removeLayoutPiece(RemoveLayoutPiece(id: piece.id)), in: shown))
    }

    /// Adds a piece of `kind` where it first fits: the top bar, then the
    /// sidebar, then the other edges.
    func add(_ kind: LayoutPieceKind) {
        guard let shown else { return }
        let candidate = editing(.addLayoutPiece(AddLayoutPiece(kind: kind, id: UUID())), in: shown)
        guard candidate == shown else {
            commit(candidate)
            return
        }
        message = String(localized: "There’s no room for \(String(localized: kind.title)).")
    }

    /// Makes `field` hold `holds`, in order, or says why it can't.
    func hold(_ holds: [LayoutHeldButton], in field: LayoutPiece) {
        guard let shown else { return }
        let candidate = editing(.resizeLayoutPiece(ResizeLayoutPiece(piece: field.holding(holds))), in: shown)
        if let problem = problem(in: candidate) {
            message = String(localized: problem.message)
            return
        }
        commit(candidate)
    }

    /// Keeps `piece` at the size it now has.
    func resize(_ piece: LayoutPiece) {
        guard let shown else { return }
        commit(editing(.resizeLayoutPiece(ResizeLayoutPiece(piece: piece)), in: shown))
    }

    /// Shares what a side has left between `piece` and `other`, the two
    /// that grow there, by `weights`, in one change.
    func share(_ piece: LayoutPiece, with other: LayoutPiece, weights: (Int, Int)) {
        guard let shown else { return }
        commit(
            editing(
                .shareLayoutRoom(
                    ShareLayoutRoom(piece: piece, weight: weights.0, other: other, otherWeight: weights.1)),
                in: shown))
    }

    /// Makes the side along `edge` `extent` wide, rounded to a rail or a
    /// wide side.
    func setWidth(of edge: LayoutEdge, to extent: Double) {
        guard let shown else { return }
        commit(
            editing(
                .setLayoutSideWidth(SetLayoutSideWidth(edge: edge, extent: BrowserLayoutEdit.settledWidth(extent))),
                in: shown))
    }

    /// Hides the region along `edge` until the pointer reaches it, or keeps
    /// it shown.
    func setAutoHides(_ edge: LayoutEdge, _ autoHides: Bool) {
        guard let shown else { return }
        commit(editing(.setLayoutEdgeAutoHides(SetLayoutEdgeAutoHides(edge: edge, autoHides: autoHides)), in: shown))
    }

    /// Hides the region along `edge` along with the sidebar, or keeps it
    /// when the sidebar hides.
    func setHidesWithSidebar(_ edge: LayoutEdge, _ hides: Bool) {
        guard let shown else { return }
        commit(
            editing(
                .setLayoutEdgeHidesWithSidebar(SetLayoutEdgeHidesWithSidebar(edge: edge, hidesWithSidebar: hides)),
                in: shown))
    }

    /// Turns the layout round, each side moving to the window's other side
    /// with its corners, and keeps new layouts and presets on that side.
    /// Today's layout follows the setting itself.
    func mirror() {
        guard let shown else { return }
        let appearance = BrowserDeviceAppearanceStore.shared
        appearance.sidebarOnRight.toggle()
        // What is picked crosses the window with the layout.
        switch selected {
        case .region(let edge): selected = .region(BrowserLayoutEdit.mirrored(edge))
        case .corner(let corner): selected = .corner(BrowserLayoutEdit.mirrored(corner))
        case .piece, nil: break
        }
        guard shown.isCustomized else { return }
        commit(editing(.mirrorLayout(MirrorLayout()), in: shown))
    }

    /// Gives `corner` to its side, its bar, or to itself.
    func give(_ corner: LayoutCorner, to owner: LayoutCornerOwner) {
        guard let shown else { return }
        let candidate = editing(.giveLayoutCorner(GiveLayoutCorner(corner: corner, owner: owner)), in: shown)
        if let problem = problem(in: candidate) {
            message = String(localized: problem.message)
            return
        }
        commit(candidate)
    }

    func apply(_ preset: LayoutPreset) {
        follow()
        guard let revision else { return }
        send(ApplyLayoutPreset(preset: preset, expectedRevision: revision))
    }

    /// Returns the layout to the one the person's settings describe.
    func reset() {
        follow()
        guard let revision else { return }
        send(ResetDeviceLayout(expectedRevision: revision))
    }

    func undo() {
        follow()
        guard let shown, let previous = undoStack.last, restore(previous) else { return }
        undoStack.removeLast()
        redoStack.append(shown)
    }

    func redo() {
        follow()
        guard let shown, let next = redoStack.last, restore(next) else { return }
        redoStack.removeLast()
        undoStack.append(shown)
    }

    // MARK: - Actions - Core

    /// The layout `preset` would give this device, to draw it before it is
    /// chosen.
    func layout(of preset: LayoutPreset) -> DeviceLayout? {
        try? core.query(PresetDeviceLayout(preset: preset))
    }

    /// What the core says against `candidate`, or nil when it would keep it.
    /// `layout` as `edit` leaves it, made by the core.
    private func editing(_ edit: LayoutEdit, in layout: DeviceLayout) -> DeviceLayout {
        (try? core.query(EditDeviceLayout(layout: layout, edit: edit, facts: .current)))?.layout ?? layout
    }

    func problem(in candidate: DeviceLayout) -> LayoutProblem? {
        return (try? core.query(CheckDeviceLayout(layout: candidate)))?.problem
    }

    private func commit(_ candidate: DeviceLayout) {
        follow()
        guard let revision else { return }
        send(ReviseDeviceLayout(layout: candidate, expectedRevision: revision))
    }

    /// Sends one change made over the layout this session read, which Undo
    /// can then take back.
    private func send(_ intent: some Intent) {
        guard let previous = shown else { return }
        do throws(Rejection) {
            _ = try core.send(intent)
            revision = core.state.deviceLayout?.revision
            if core.state.deviceLayout != previous {
                undoStack.append(previous)
                if undoStack.count > Self.historyLimit { undoStack.removeFirst() }
                redoStack = []
            }
            message = nil
        } catch {
            refuse(error)
        }
    }

    /// Puts `layout` back, the person's settings when it followed them.
    /// Whether the core took it.
    private func restore(_ layout: DeviceLayout) -> Bool {
        guard let revision else { return false }
        do throws(Rejection) {
            if layout.isCustomized {
                _ = try core.send(ReviseDeviceLayout(layout: layout, expectedRevision: revision))
            } else {
                _ = try core.send(ResetDeviceLayout(expectedRevision: revision))
            }
            self.revision = core.state.deviceLayout?.revision
            message = nil
            return true
        } catch {
            refuse(error)
            return false
        }
    }

    private func refuse(_ rejection: Rejection) {
        // A layout rule refused says which, in its own words.
        message = rejection.layoutRefused.map { String(localized: $0.problem.message) } ?? rejection.explanation
        // A layout changed elsewhere since this session read it: start over
        // from the one that stands.
        follow()
    }
}
