import AppKit

/// Handles secondary clicks and held presses on a navigation button.
/// Ordinary clicks stay with the SwiftUI button underneath.
@MainActor
final class BrowserNavigationMenuTriggerView: NSView {
    // MARK: - Variables

    var makeMenu: () -> NSMenu? = { nil }
    var canOpenOnHold: () -> Bool = { false }

    private var press: NSEvent?
    private var releaseCount: UInt32 = 0
    private var tracksSystemPointer = false
    private var pressMonitor: Any?
    /// Runs while that press may still be held long enough to open the menu.
    private var holdTimer: Timer?

    // MARK: - Actions - Mouse

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let event = NSApp.currentEvent, let hit = super.hitTest(point) else { return nil }
        if Self.isSecondary(event) { return hit }
        if event.type == .leftMouseDown { timeHold(of: event) }
        return nil
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil { endHold() }
    }

    override func rightMouseDown(with event: NSEvent) {
        guard let menu = makeMenu() else { return }
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }

    override func mouseDown(with event: NSEvent) {
        guard event.modifierFlags.contains(.control) else {
            super.mouseDown(with: event)
            return
        }
        guard let menu = makeMenu() else { return }
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }

    private static func isSecondary(_ event: NSEvent) -> Bool {
        switch event.type {
        case .rightMouseDown, .rightMouseUp, .rightMouseDragged:
            true
        case .leftMouseDown, .leftMouseUp:
            event.modifierFlags.contains(.control)
        default:
            false
        }
    }

    // MARK: - Actions - Hold

    /// Waits for `press`, which the button underneath takes, to be held as
    /// long as a long press.
    private func timeHold(of press: NSEvent) {
        guard self.press !== press else { return }
        endHold()
        self.press = press
        releaseCount = CGEventSource.counterForEventType(.combinedSessionState, eventType: .leftMouseUp)
        tracksSystemPointer = NSEvent.pressedMouseButtons & 1 != 0
        // Track the button's own event stream. A release or a drag away
        // cancels the hold without taking the event from the SwiftUI button.
        pressMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseUp, .leftMouseDown, .leftMouseDragged]) {
            [weak self] event in
            guard let self else { return event }
            if event.type != .leftMouseDragged || event.window !== window
                || !bounds.contains(convert(event.locationInWindow, from: nil))
            {
                endHold()
            }
            return event
        }
        let timer = Timer(timeInterval: CrestMotion.longPressRecognitionDelay, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.holdElapsed() }
        }
        RunLoop.main.add(timer, forMode: .common)
        holdTimer = timer
    }

    private func endHold() {
        if let pressMonitor { NSEvent.removeMonitor(pressMonitor) }
        pressMonitor = nil
        press = nil
        holdTimer?.invalidate()
        holdTimer = nil
    }

    /// Opens the menu below the control if the press still rests on it and
    /// the control offers a menu.
    private func holdElapsed() {
        let held = press
        endHold()
        // A nested tracking loop can consume a release before the monitor
        // sees it. Check for any release since this button took the press.
        guard let window, window.isKeyWindow, let held, held.window === window,
            CGEventSource.counterForEventType(.combinedSessionState, eventType: .leftMouseUp) == releaseCount,
            canOpenOnHold()
        else { return }
        // Events sent directly to the window need not move the system
        // pointer. For those the local monitor tracks the drag and release.
        if tracksSystemPointer {
            guard NSEvent.pressedMouseButtons & 1 != 0,
                bounds.contains(convert(window.mouseLocationOutsideOfEventStream, from: nil))
            else { return }
        }
        cancelPress(in: window, number: held.eventNumber)
        presentMenuBelowControl()
    }

    /// Ends the button's press as one let go away from it, which does nothing,
    /// since the menu takes the release.
    private func cancelPress(in window: NSWindow, number: Int) {
        let away = NSPoint(x: -window.frame.width, y: -window.frame.height)
        for type in [NSEvent.EventType.leftMouseDragged, .leftMouseUp] {
            guard
                let event = NSEvent.mouseEvent(
                    with: type, location: away, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: window.windowNumber, context: nil, eventNumber: number, clickCount: 1,
                    pressure: 0)
            else { continue }
            window.sendEvent(event)
        }
    }

    // MARK: - Actions - Menu

    /// Opens the menu below the control, for a held press and for an
    /// accessibility client's Show Menu, which comes with no pointer to place
    /// it at.
    func presentMenuBelowControl() {
        let below = NSPoint(x: bounds.minX, y: isFlipped ? bounds.maxY : bounds.minY)
        makeMenu()?.popUp(positioning: nil, at: below, in: self)
    }
}
