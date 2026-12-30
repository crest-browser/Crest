import CoreGraphics
import Foundation
// Real key presses: "ctrl" says it is down already, "+ctrl" presses it, "-ctrl" lets it go, a number waits that many milliseconds.
let modifiers: [String: (CGKeyCode, CGEventFlags)] = ["ctrl": (59, .maskControl), "shift": (56, .maskShift)]
let codes: [String: CGKeyCode] = ["tab": 48, "w": 13, "a": 0, "1": 18, "2": 19, "4": 21, "9": 25, "left": 123, "right": 124, "up": 126, "down": 125, "return": 36, "escape": 53]
let source = CGEventSource(stateID: .hidSystemState)
var flags: CGEventFlags = []
func post(_ code: CGKeyCode, _ down: Bool, _ extra: CGEventFlags = [], isModifier: Bool = false) {
    let e = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: down)
    if isModifier { e?.type = .flagsChanged }
    e?.flags = flags.union(extra); e?.post(tap: .cghidEventTap); usleep(40000)
}
for word in CommandLine.arguments.dropFirst() {
    let name = String(word.dropFirst())
    if let ms = Int(word), ms > 9 { usleep(UInt32(ms) * 1000) }
    else if let (_, flag) = modifiers[word] { flags.insert(flag) }
    else if word.hasPrefix("+"), let (code, flag) = modifiers[name] { flags.insert(flag); post(code, true, isModifier: true) }
    else if word.hasPrefix("-"), let (code, flag) = modifiers[name] { flags.remove(flag); post(code, false, isModifier: true) }
    else if let code = codes[word] {
        let extra: CGEventFlags = (123...126).contains(code) ? [.maskNumericPad, .maskSecondaryFn] : []
        post(code, true, extra); post(code, false, extra)
    } else { print("UNKNOWN key", word) }
}
