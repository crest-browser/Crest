import CoreGraphics
import Foundation
// typekeys <count> <ms between keys>: types letters as a keyboard does.
let a = CommandLine.arguments, n = Int(a[1])!, gap = Double(a[2])! / 1000
let codes: [CGKeyCode] = [0, 1, 2, 3, 5, 4, 38, 40]
let source = CGEventSource(stateID: .hidSystemState)
var next = Date()
for i in 0..<n {
    for down in [true, false] {
        let e = CGEvent(keyboardEventSource: source, virtualKey: codes[i % codes.count], keyDown: down)
        e?.flags = []; e?.post(tap: .cghidEventTap)
        if down { usleep(15000) }
    }
    next += gap; Thread.sleep(until: next)
}
