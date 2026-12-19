import AppKit
import Carbon.HIToolbox
import SwiftUI

/// Whether a layout control's list stands open, the Space Selector's or the
/// Extensions button's, and where the control's plate is in growing into it
/// and folding back.
///
/// Opening grows the plate at once. Closing fades the rows first, then folds
/// the plate back onto the control, and only then takes the list away, so the
/// region keeps drawing it until it has folded. Picking a row glides the
/// selection to it before the list closes, as the window switches Space.
/// While the list stands open, a click anywhere else closes it, as a menu's
/// does, and so does Escape.
@MainActor @Observable
final class BrowserLayoutPlatePresentation {
    // MARK: - Types

    /// Where the list stands in opening and closing.
    struct Phase: Equatable {
        static let closed = Phase(isListed: false, isGrown: false, showsRows: false)
        static let open = Phase(isListed: true, isGrown: true, showsRows: true)
        /// The rows have faded; the plate is about to fold.
        static let fading = Phase(isListed: true, isGrown: true, showsRows: false)
        /// The plate folds back onto the control.
        static let folding = Phase(isListed: true, isGrown: false, showsRows: false)

        /// Whether the region draws the list's plate.
        let isListed: Bool
        /// Whether the plate stands at the list's full size rather than the
        /// control's.
        let isGrown: Bool
        /// Whether the list's rows show.
        let showsRows: Bool
    }

    // MARK: - Variables

    private(set) var phase = Phase.closed
    /// Where the control that opened the list stands in the window, which
    /// the list grows out of, and how it stands there.
    private(set) var controlFrame = CGRect.zero
    private(set) var form = BrowserLayoutPieceForm.bar
    /// The row picked from the list, which the selection glides to.
    private(set) var pickedID: UUID?
    /// Where the grown plate stands in the window, which the list reports.
    @ObservationIgnored var plateFrame = CGRect.zero

    @ObservationIgnored private var pending: Task<Void, Never>?
    @ObservationIgnored private var monitor: Any?

    var isOpen: Bool { phase == .open }

    // MARK: - Mutators

    /// Opens the list out of the control standing at `frame` in the window,
    /// or closes it while it stands open.
    func toggle(from frame: CGRect, form: BrowserLayoutPieceForm) {
        if isOpen { close() } else { open(from: frame, form: form) }
    }

    func open(from frame: CGRect, form: BrowserLayoutPieceForm) {
        pending?.cancel()
        controlFrame = frame
        self.form = form
        pickedID = nil
        phase = .open
        watchEvents()
    }

    /// Fades the rows, folds the plate, then takes the list away.
    func close() {
        guard phase.isListed, phase != .folding else { return }
        pending?.cancel()
        phase = .fading
        pending = Task { [weak self] in
            try? await Task.sleep(for: .seconds(CrestMotion.plateRowsOutTransition))
            guard !Task.isCancelled, let self else { return }
            self.phase = .folding
            try? await Task.sleep(for: .seconds(CrestMotion.plateMorphTransition))
            guard !Task.isCancelled else { return }
            self.finish()
        }
    }

    /// Glides the selection to `id`'s row, then picks it, as a Space shows,
    /// and folds the list.
    func pick(_ id: UUID, select: @escaping (UUID) -> Void) {
        guard isOpen else { return }
        pickedID = id
        pending?.cancel()
        pending = Task { [weak self] in
            try? await Task.sleep(for: .seconds(CrestMotion.plateSelectionTransition))
            guard !Task.isCancelled, let self else { return }
            select(id)
            self.close()
        }
    }

    /// Folds the list and then does `action`, on the next turn of the main
    /// actor, as a row's action leads elsewhere.
    func close(then action: @escaping @MainActor () -> Void) {
        close()
        Task { @MainActor in
            await Task.yield()
            action()
        }
    }

    /// The control that opened the list moved, as the window or its layout
    /// did, and the list follows it.
    func controlMoved(to frame: CGRect) {
        if phase.isListed { controlFrame = frame }
    }

    /// Takes the list away at once, as when the editor opens over it.
    func dismiss() {
        pending?.cancel()
        finish()
    }

    private func finish() {
        phase = .closed
        pickedID = nil
        plateFrame = .zero
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }

    // MARK: - Mutators - Events

    /// Closes the list on a click outside it and on Escape, taking the event
    /// for itself. A click on the control is left to the control, which
    /// closes it.
    private func watchEvents() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .keyDown]) {
            [weak self] event in
            // Monitors run on the main thread, where the event arrives.
            nonisolated(unsafe) let event = event
            let takes = MainActor.assumeIsolated { self?.takes(event) ?? false }
            return takes ? nil : event
        }
    }

    /// Whether `event` closes the list, which then takes it.
    private func takes(_ event: NSEvent) -> Bool {
        guard isOpen else { return false }
        if event.type == .keyDown {
            guard event.keyCode == UInt16(kVK_Escape) else { return false }
            close()
            return true
        }
        guard let content = event.window?.contentView else { return false }
        let point = CGPoint(x: event.locationInWindow.x, y: content.bounds.height - event.locationInWindow.y)
        if plateFrame.contains(point) || controlFrame.contains(point) { return false }
        close()
        return true
    }
}
