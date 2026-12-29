import CoreGraphics
import Foundation
// swipe x y total steps holdSeconds : a two-finger swipe that stops half way for holdSeconds, then cancels back.
let a = CommandLine.arguments
let place = CGPoint(x: Double(a[1])!, y: Double(a[2])!), total = Double(a[3])!, steps = Int(a[4])!, hold = Double(a[5])!
CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: place, mouseButton: .left)?.post(tap: .cghidEventTap); usleep(200000)
func send(_ dx: Double, _ phase: Int64) {
    let e = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: 0, wheel2: Int32(dx), wheel3: 0)
    e?.location = place
    e?.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
    e?.setIntegerValueField(.scrollWheelEventScrollPhase, value: phase); e?.post(tap: .cghidEventTap); usleep(16000)
}
send(total / Double(steps), 1); for _ in 1..<steps { send(total / Double(steps), 2) }
usleep(UInt32(hold * 1_000_000)); send(0, 4)
