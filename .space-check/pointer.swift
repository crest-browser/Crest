import AppKit
let a = CommandLine.arguments
func at() -> CGPoint { CGPoint(x: Double(a[2])!, y: Double(a[3])!) }
func post(_ t: CGEventType) {
    let e = CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: at(), mouseButton: .left)
    e?.setIntegerValueField(.mouseEventClickState, value: t == .mouseMoved ? 0 : 1); e?.post(tap: .cghidEventTap); usleep(60000)
}
post(.mouseMoved)
switch a[1] {
case "click": post(.leftMouseDown); post(.leftMouseUp)
// A mouse wheel's tick, up and down.
case "tick": for _ in 0..<Int(a[5])! { CGEvent(scrollWheelEvent2Source: nil, units: .line, wheelCount: 1, wheel1: Int32(a[4])!, wheel2: 0, wheel3: 0)?.post(tap: .cghidEventTap); usleep(80000) }
// A trackpad's sideways points.
case "swipe": for _ in 0..<Int(a[5])! { CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: 0, wheel2: Int32(a[4])!, wheel3: 0)?.post(tap: .cghidEventTap); usleep(30000) }
// Holds, carries to a second point and drops there.
case "carry":
    func go(_ t: CGEventType, _ x: Double, _ y: Double) { let e = CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: CGPoint(x: x, y: y), mouseButton: .left); e?.setIntegerValueField(.mouseEventClickState, value: 1); e?.post(tap: .cghidEventTap) }
    let x = Double(a[2])!, y = Double(a[3])!, tx = Double(a[4])!, ty = Double(a[5])!
    go(.leftMouseDown, x, y); usleep(700000)
    for k in 1...30 { let f = Double(k) / 30; go(.leftMouseDragged, x + (tx - x) * f, y + (ty - y) * f); usleep(30000) }
    usleep(900000); go(.leftMouseUp, tx, ty)
default: break
}
