import CoreGraphics
import Foundation
// acts <newtab|paste|letters> <times>: presses keys as a keyboard does.
let mode = CommandLine.arguments[1], times = Int(CommandLine.arguments[2])!
let source = CGEventSource(stateID: .hidSystemState)
func press(_ code: CGKeyCode, _ flags: CGEventFlags = [], gap: useconds_t) {
    for down in [true, false] {
        let e = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: down)
        e?.flags = flags; e?.post(tap: .cghidEventTap)
        if down { usleep(12000) }
    }
    usleep(gap)
}
let letters: [CGKeyCode] = [1, 4, 5, 0, 38]
for i in 0..<times {
    switch mode {
    case "newtab":
        press(17, .maskCommand, gap: 60000)
        for l in letters { press(l, gap: 50000) }
        usleep(100000); press(53, gap: 90000); press(53, gap: 90000)
    case "paste": press(9, .maskCommand, gap: 180000)
    default: press(letters[i % letters.count], gap: 100000)
    }
}
