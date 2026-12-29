// Which keys answer an alert that starts on Cancel. Variants: plain, and a Cancel that also hears Escape.
import AppKit
let app = NSApplication.shared; app.setActivationPolicy(.regular); app.activate(ignoringOtherApps: true)
let w = NSWindow(contentRect: NSRect(x: 200, y: 200, width: 700, height: 500), styleMask: [.titled, .closable], backing: .buffered, defer: false)
w.makeKeyAndOrderFront(nil)
func key(_ code: UInt16, _ chars: String, _ win: NSWindow) {
    for t in [NSEvent.EventType.keyDown, .keyUp] {
        NSApp.sendEvent(NSEvent.keyEvent(with: t, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: win.windowNumber, context: nil, characters: chars, charactersIgnoringModifiers: chars, isARepeat: false, keyCode: code)!)
    }
}
@MainActor func run() async {
    for title in ["Cancel", "Abbrechen"] { for (name, code, chars) in [("Return", UInt16(36), "\r"), ("Escape", 53, "\u{1b}"), ("Space", 49, " "), ("Command-period", 47, ".")] {
        let a = NSAlert(); a.messageText = "Send this form again?"; a.informativeText = "Words"; a.alertStyle = .warning
        a.addButton(withTitle: title); let s = a.addButton(withTitle: "Send Again"); s.hasDestructiveAction = true
        var r = "nothing"
        a.beginSheetModal(for: w) { r = $0 == .alertFirstButtonReturn ? "cancel" : $0 == .alertSecondButtonReturn ? "SENDS" : "other \($0.rawValue)" }
        try? await Task.sleep(for: .seconds(1))
        print("PROBE keys", a.buttons.map { "\($0.title)=\($0.keyEquivalent.debugDescription)" }, "first", String(describing: a.window.firstResponder).prefix(60))
        key(code, chars, a.window); try? await Task.sleep(for: .seconds(1))
        print("PROBE", title, name, r); fflush(stdout)
        if r == "nothing" { w.endSheet(a.window); try? await Task.sleep(for: .milliseconds(500)) }
    } }
    exit(0)
}
Task { @MainActor in await run() }
app.run()
