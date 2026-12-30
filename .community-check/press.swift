// press <key or cmd+key or milliseconds>...: real key events in order, with the waits given.
import CoreGraphics
import Foundation
let codes: [String: CGKeyCode] = ["a": 0, "s": 1, "x": 7, "c": 8, "z": 6, "e": 14, "w": 13, "t": 17, "b": 11, "n": 45, "l": 37, "right": 124, "esc": 53, "return": 36]
let src = CGEventSource(stateID: .hidSystemState)
func post(_ code: CGKeyCode, _ down: Bool, _ flags: CGEventFlags) { let e = CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: down); e?.flags = flags; e?.post(tap: .cghidEventTap); usleep(8000) }
for word in CommandLine.arguments.dropFirst() {
    if let ms = UInt32(word) { usleep(ms * 1000); continue }
    let cmd = word.hasPrefix("cmd+"); guard let code = codes[cmd ? String(word.dropFirst(4)) : word] else { print("NO KEY", word); exit(1) }
    if cmd { post(55, true, .maskCommand) }
    post(code, true, cmd ? .maskCommand : []); post(code, false, cmd ? .maskCommand : [])
    if cmd { post(55, false, []) }
}
