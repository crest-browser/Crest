import AppKit

/// While a shortcut control waits, take its next key before any menu or
/// browser command. The visible button and its focus stay in the document.
@MainActor
final class BrowserShortcutKeyCatcherView: NSView {
    // MARK: - Static Variables

    private static let escape = BrowserShortcut(key: .special(.escape), modifiers: [])
    private static let deletes = [
        BrowserShortcut(key: .special(.delete), modifiers: []),
        BrowserShortcut(key: .special(.forwardDelete), modifiers: []),
    ]

    // MARK: - Variables

    private let canClear: Bool
    private var reply: (@MainActor (Data) -> Void)?
    private var queued: Data?
    private var monitor: Any?
    override var acceptsFirstResponder: Bool { true }

    // MARK: - Initializers

    init(in view: NSView, request: Data, reply: @escaping @MainActor (Data) -> Void) throws {
        let control = try WireReader.payload(request, ShortcutCaptureRequest.init(from:))
        canClear = control.canClear
        let y = view.isFlipped ? control.top : view.bounds.height - control.top - control.height
        let frame = NSRect(x: control.left, y: y, width: control.width, height: control.height)
        guard [control.left, y, control.width, control.height].allSatisfy(\.isFinite),
            control.width > 0, control.height > 0, view.bounds.intersects(frame)
        else { throw WireError.malformed("Unavailable shortcut control") }
        super.init(frame: frame)
        self.reply = reply
        view.addSubview(self)
        guard let window, window.isKeyWindow, window.makeFirstResponder(self) else {
            stop()
            return
        }
        monitor = NSEvent.addLocalMonitorForEvents(
            matching: [.keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak self] event in
            guard let self else { return event }
            if event.type != .keyDown {
                if event.window != self.window || !self.bounds.contains(self.convert(event.locationInWindow, from: nil))
                {
                    self.stop()
                }
                return event
            }
            guard self.window?.isKeyWindow == true, self.window?.firstResponder === self,
                !self.isHiddenOrHasHiddenAncestor
            else { return event }
            if !event.isARepeat { self.handle(event) }
            return nil
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    isolated deinit {
        if let monitor { NSEvent.removeMonitor(monitor) }
    }

    // MARK: - Actions - Keys

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func resignFirstResponder() -> Bool {
        let resigns = super.resignFirstResponder()
        if resigns { DispatchQueue.main.async { [weak self] in self?.stop() } }
        return resigns
    }

    func stop(_ data: Data = Data()) {
        let reply = self.reply
        self.reply = nil
        queued = nil
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        if window?.firstResponder === self { window?.makeFirstResponder(superview) }
        removeFromSuperview()
        reply?(data)
    }

    /// Search keeps first responder while WebKit processes the last combination.
    func nextKey(_ reply: @escaping @MainActor (Data) -> Void) {
        guard !canClear, monitor != nil, self.reply == nil, window?.firstResponder === self else {
            return reply(Data())
        }
        if let queued {
            self.queued = nil
            reply(queued)
        } else {
            self.reply = reply
        }
    }

    private func handle(_ event: NSEvent) {
        let shortcut = BrowserShortcut(event: event)
        if shortcut == Self.escape { return stop() }
        guard canClear || shortcut != nil else { return }
        let clears = canClear && shortcut.map(Self.deletes.contains) == true
        var writer = WireWriter()
        ShortcutCapture(clears: clears, keys: shortcut?.keys).encode(into: &writer)
        let data = Data(writer.bytes)
        if canClear { return stop(data) }
        if let reply {
            self.reply = nil
            reply(data)
        } else {
            queued = data
        }
    }
}
