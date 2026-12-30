// hold <key code> <repeats> <modifier>...: one press held long enough to repeat, as a real keyboard sends it.
import CoreGraphics
import Foundation
let a = CommandLine.arguments; let code = CGKeyCode(a[1])!, times = Int(a[2])!
var flags: CGEventFlags = []; for m in a.dropFirst(3) { flags.insert(["cmd": .maskCommand, "opt": .maskAlternate, "shift": .maskShift][m]!) }
let src = CGEventSource(stateID: .hidSystemState)
func post(_ down: Bool, _ again: Bool) { let e = CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: down)!; e.flags = flags; e.setIntegerValueField(.keyboardEventAutorepeat, value: again ? 1 : 0); e.post(tap: .cghidEventTap) }
post(true, false); usleep(500_000); for _ in 0..<times { post(true, true); usleep(60_000) }; post(false, false)
