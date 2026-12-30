// press <key or cmd+key or milliseconds>...: real key events in order, with the waits given.
import CoreGraphics
import Foundation
let codes: [String: CGKeyCode] = ["a": 0, "s": 1, "x": 7, "c": 8, "z": 6, "e": 14, "w": 13, "t": 17, "b": 11, "n": 45, "l": 37, "right": 124, "esc": 53, "return": 36, "q": 12, "delete": 51, "left": 123]
// "shift+cmd+left" holds both keys.
let src = CGEventSource(stateID: .hidSystemState)
func post(_ code: CGKeyCode, _ down: Bool, _ flags: CGEventFlags) { let e = CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: down); e?.flags = flags; e?.post(tap: .cghidEventTap); usleep(8000) }
for word in CommandLine.arguments.dropFirst() {
    if let ms = UInt32(word) { usleep(ms * 1000); continue }
    let shift = word.hasPrefix("shift+"), rest = shift ? String(word.dropFirst(6)) : word
    let cmd = rest.hasPrefix("cmd+"); guard let code = codes[cmd ? String(rest.dropFirst(4)) : rest] else { print("NO KEY", word); exit(1) }
    var flags: CGEventFlags = cmd ? .maskCommand : []; if shift { flags.insert(.maskShift); post(56, true, .maskShift) }
    if cmd { post(55, true, flags) }
    post(code, true, flags); post(code, false, flags)
    if cmd { post(55, false, shift ? .maskShift : []) }; if shift { post(56, false, []) }
}
