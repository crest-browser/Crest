import SwiftUI

/// One window's layout editing, which lasts while the editor shows: the piece
/// being dragged and where it would land, where each piece was last drawn,
/// and the window's own undo history.
///
/// Every change is a whole candidate layout the core checks and keeps, at the
/// revision the editor last read, so an edit from another window or from
/// Settings is never overwritten. The core owns what is legal; the session
/// only proposes.
@MainActor
@Observable
final class BrowserLayoutEditorSession {
    // MARK: - Types

    /// Where a dragged piece would land.
    enum Target: Equatable {
        /// Down a side's column, before the item at `index`.
        case column(LayoutEdge, index: Int)
        /// Into a row, before the piece at `index`.
        case row(LayoutEdge, rowID: UUID, index: Int)
        /// A new row of a bar, before the row at `index`.
        case newRow(LayoutEdge, index: Int)
        /// An edge that is closed, opened to hold the piece.
        case openEdge(LayoutEdge)
    }

    /// The piece being dragged, and where it would land now.
    struct Drag: Equatable {
        let piece: LayoutPiece
        var location: CGPoint
        var target: Target?
        /// The layout with the piece where it would land, when the core
        /// keeps it.
        var candidate: DeviceLayout?
        /// What the core says against landing there.
        var problem: LayoutProblem?
    }

    // MARK: - Variables

    var drag: Drag?
    /// What the core last refused, shown until the next change.
    private(set) var message: String?
    private var undoStack: [DeviceLayout] = []
    private var redoStack: [DeviceLayout] = []
    /// Where the editor last drew each piece and row, which a drag reads.
    @ObservationIgnored var frames = BrowserLayoutEditorFrames()
    @ObservationIgnored private let core: CrestCore

    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }

    /// The layout every window wears now.
    var shown: DeviceLayout? {
        core.state.deviceLayout
    }

    // MARK: - Initializers

    /// A session editing the layout `core` keeps.
    init(core: CrestCore) {
        self.core = core
    }

    // MARK: - Actions - Dragging

    /// Picks `piece` up at `location`.
    func lift(_ piece: LayoutPiece, at location: CGPoint) {
        guard drag?.piece.id != piece.id else { return }
        message = nil
        drag = Drag(piece: piece, location: location)
    }

    /// Moves the dragged piece to `location`, over `target`.
    func move(to location: CGPoint, over target: Target?) {
        guard var drag, let shown else { return }
        drag.location = location
        if drag.target != target {
            drag.target = target
            let candidate = target.map { BrowserLayoutEdit.moving(drag.piece, to: $0, in: shown) }
            drag.problem = candidate.flatMap(problem(in:))
            drag.candidate = drag.problem == nil ? candidate : nil
        }
        self.drag = drag
    }

    /// Puts the dragged piece down where it would land, if the core keeps it
    /// there.
    func drop() {
        guard let drag else { return }
        self.drag = nil
        if let candidate = drag.candidate {
            commit(candidate)
        } else if let problem = drag.problem {
            message = String(localized: problem.message)
        }
    }

    func cancelDrag() {
        drag = nil
    }

    // MARK: - Actions - Changes

    /// Takes `piece` out of the layout.
    func remove(_ piece: LayoutPiece) {
        guard let shown else { return }
        commit(BrowserLayoutEdit.removing(piece.id, from: shown).layout)
    }

    /// Adds a piece of `kind` where it first fits: the top bar, then the
    /// sidebar, then the other edges.
    func add(_ kind: LayoutPieceKind) {
        guard let shown else { return }
        let piece = kind.placed(id: UUID(), inSideColumn: false)
        for target in BrowserLayoutEdit.places(for: piece, in: shown) {
            let candidate = BrowserLayoutEdit.moving(piece, to: target, in: shown)
            if problem(in: candidate) == nil {
                commit(candidate)
                return
            }
        }
        message = String(localized: "There’s no room for \(String(localized: kind.title)).")
    }

    /// Gives `piece` `units`, or lets it grow into the room its row has left.
    func resize(_ piece: LayoutPiece, units: Int, grows: Bool) {
        guard let shown else { return }
        commit(BrowserLayoutEdit.resizing(piece.id, units: units, grows: grows, in: shown))
    }

    /// Makes the side along `edge` `extent` wide, rounded to a rail or a
    /// wide side.
    func setWidth(of edge: LayoutEdge, to extent: Double) {
        guard let shown else { return }
        commit(BrowserLayoutEdit.settingExtent(of: edge, to: BrowserLayoutEdit.settledWidth(extent), in: shown))
    }

    /// Hides the region along `edge` until the pointer reaches it, or keeps
    /// it shown.
    func setAutoHides(_ edge: LayoutEdge, _ autoHides: Bool) {
        guard let shown else { return }
        commit(BrowserLayoutEdit.settingAutoHides(of: edge, to: autoHides, in: shown))
    }

    func apply(_ preset: LayoutPreset) {
        guard let shown else { return }
        send(ApplyLayoutPreset(preset: preset, expectedRevision: shown.revision), undoing: shown)
    }

    /// Returns the layout to the one the person's settings describe.
    func reset() {
        guard let shown else { return }
        send(ResetDeviceLayout(expectedRevision: shown.revision), undoing: shown)
    }

    func undo() {
        guard let shown, let previous = undoStack.popLast() else { return }
        redoStack.append(shown)
        restore(previous, over: shown)
    }

    func redo() {
        guard let shown, let next = redoStack.popLast() else { return }
        undoStack.append(shown)
        restore(next, over: shown)
    }

    // MARK: - Actions - Core

    /// What the core says against `candidate`, or nil when it would keep it.
    func problem(in candidate: DeviceLayout) -> LayoutProblem? {
        return (try? core.query(CheckDeviceLayout(layout: candidate)))?.problem
    }

    private func commit(_ candidate: DeviceLayout) {
        guard let shown else { return }
        send(ReviseDeviceLayout(layout: candidate, expectedRevision: shown.revision), undoing: shown)
    }

    private func send(_ intent: some Intent, undoing previous: DeviceLayout) {
        do throws(Rejection) {
            _ = try core.send(intent)
            if core.state.deviceLayout != previous {
                undoStack.append(previous)
                redoStack = []
            }
            message = nil
        } catch {
            message = error.explanation
        }
    }

    /// Puts `layout` back over `shown`, the person's settings when it
    /// followed them.
    private func restore(_ layout: DeviceLayout, over shown: DeviceLayout) {
        do throws(Rejection) {
            if layout.isCustomized {
                _ = try core.send(ReviseDeviceLayout(layout: layout, expectedRevision: shown.revision))
            } else {
                _ = try core.send(ResetDeviceLayout(expectedRevision: shown.revision))
            }
            message = nil
        } catch {
            message = error.explanation
        }
    }
}
