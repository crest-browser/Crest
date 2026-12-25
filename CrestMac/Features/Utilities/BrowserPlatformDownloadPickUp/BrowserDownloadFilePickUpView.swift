import AppKit

/// The AppKit side of ``BrowserDownloadFilePickUp``: a click opens the
/// file, and a drag lifts the file's picture from exactly where it lies
/// and carries the file itself, as Finder hands a file to another window
/// or app.
///
/// What travels is the file, copied wherever it is put down, so a folder
/// copies it and a page or an app takes it in. A file put down nowhere that
/// takes it slides back, whole, from where it was let go to where it was
/// lifted from, and is handed back to its place the moment it lands, so it
/// never vanishes on the way. Secondary clicks pass through to the menu of
/// the control underneath.
@MainActor
final class BrowserDownloadFilePickUpView: NSView, NSDraggingSource {
    // MARK: - Types

    /// The picture travelling with the pointer: what it shows, and where it
    /// was lifted from, on screen and against the pointer.
    private struct Carried {
        let picture: NSImage
        let origin: CGRect
        let grip: CGVector
    }

    // MARK: - Static Variables

    /// How far the pointer moves with the button down before the file is
    /// lifted rather than clicked.
    private static let liftDistance: CGFloat = 3
    /// How far through its slide back the picture hands the file back to its
    /// place: within a point of it, where the slide only eases in.
    private static let handBackShare = 0.8
    /// How long the picture stays over the file put back, so the file shows
    /// in its place before the picture goes.
    private static let handBackOverlap: Duration = .milliseconds(33)

    // MARK: - Variables

    /// The finished file at its destination.
    var fileURL: URL?
    /// Where the file's picture lies in this view, so it is lifted from there.
    var pictureFrame: CGRect = .zero
    /// The picture as it shows, drawn at a display scale, for the drag to
    /// carry.
    var drawPicture: (CGFloat) -> NSImage? = { _ in nil }
    var hand = BrowserDownloadFilePickUp.Hand()

    /// The press that may become a lift, until it lifts or lets go.
    private var press: NSEvent?
    private var carried: Carried?

    override var isFlipped: Bool { true }

    // MARK: - Actions - Mouse

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let event = NSApp.currentEvent, Self.isPrimary(event) else { return nil }
        return super.hitTest(point)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func mouseDown(with event: NSEvent) {
        press = event
        hand.press(true)
    }

    override func mouseDragged(with event: NSEvent) {
        guard let press, carried == nil else { return }
        let start = press.locationInWindow
        let now = event.locationInWindow
        guard hypot(now.x - start.x, now.y - start.y) >= Self.liftDistance else { return }
        lift(from: press)
    }

    override func mouseUp(with event: NSEvent) {
        guard press != nil, carried == nil else { return }
        press = nil
        hand.press(false)
        if bounds.contains(convert(event.locationInWindow, from: nil)) {
            hand.open()
        }
    }

    private static func isPrimary(_ event: NSEvent) -> Bool {
        switch event.type {
        case .leftMouseDown, .leftMouseDragged, .leftMouseUp:
            !event.modifierFlags.contains(.control)
        default:
            false
        }
    }

    // MARK: - Actions - Dragging

    /// Lifts the picture from where it lies, under the pointer exactly where
    /// the press caught it, and carries the file.
    private func lift(from press: NSEvent) {
        hand.press(false)
        guard let fileURL else {
            self.press = nil
            return
        }
        let item = NSDraggingItem(pasteboardWriter: fileURL as NSURL)
        let picture = drawPicture(window?.backingScaleFactor ?? 2) ?? NSWorkspace.shared.icon(forFile: fileURL.path)
        item.setDraggingFrame(pictureFrame, contents: picture)
        let origin = window?.convertToScreen(convert(pictureFrame, to: nil)) ?? .zero
        let pressedAt = window?.convertPoint(toScreen: press.locationInWindow) ?? .zero
        carried = Carried(
            picture: picture, origin: origin,
            grip: CGVector(dx: pressedAt.x - origin.minX, dy: pressedAt.y - origin.minY))
        let session = beginDraggingSession(with: [item], event: press, source: self)
        // The picture comes back by this view's own slide, which hands it to
        // its place as it lands rather than after the system lets it fade.
        session.animatesToStartingPositionsOnCancelOrFail = false
        session.draggingFormation = .none
        hand.lift()
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext)
        -> NSDragOperation
    {
        .copy
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        press = nil
        guard let carried, operation.isEmpty else {
            self.carried = nil
            hand.put(!operation.isEmpty)
            return
        }
        slideBack(carried)
    }

    /// Slides the picture let go of back from under the pointer to where it
    /// was lifted from, whole, and puts the file back in its place as it
    /// lands, before the sliding picture goes.
    private func slideBack(_ carried: Carried) {
        let pointer = NSEvent.mouseLocation
        let start = CGRect(
            origin: CGPoint(x: pointer.x - carried.grip.dx, y: pointer.y - carried.grip.dy),
            size: carried.origin.size)
        let panel = NSPanel(
            contentRect: start, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.level = .popUpMenu
        panel.isReleasedWhenClosed = false
        let image = NSImageView(image: carried.picture)
        image.imageScaling = .scaleProportionallyUpOrDown
        panel.contentView = image
        panel.orderFrontRegardless()
        let hand = hand
        NSAnimationContext.runAnimationGroup { context in
            context.duration = CrestMotion.utilityFanRevealTransition
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.3, 1)
            panel.animator().setFrame(carried.origin, display: true)
        }
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(CrestMotion.utilityFanRevealTransition * Self.handBackShare))
            self?.carried = nil
            hand.put(false)
            try? await Task.sleep(for: Self.handBackOverlap)
            panel.orderOut(nil)
        }
    }
}
