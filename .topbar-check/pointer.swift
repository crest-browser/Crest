import AppKit
import CoreGraphics
let a = CommandLine.arguments
func post(_ t: CGEventType, _ p: CGPoint, _ clicks: Int64 = 1) {
    let e = CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: p, mouseButton: .left)
    e?.setIntegerValueField(.mouseEventClickState, value: t == .mouseMoved ? 0 : clicks)
    e?.post(tap: .cghidEventTap)
    usleep(60000)
}
func at(_ i: Int) -> CGPoint { CGPoint(x: Double(a[i])!, y: Double(a[i + 1])!) }
switch a[1] {
case "move": post(.mouseMoved, at(2)); post(.mouseMoved, at(2))
case "click": post(.mouseMoved, at(2)); post(.leftMouseDown, at(2)); post(.leftMouseUp, at(2))
case "optclick":
    post(.mouseMoved, at(2))
    for t in [CGEventType.leftMouseDown, .leftMouseUp] {
        let e = CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: at(2), mouseButton: .left)
        e?.flags = .maskAlternate; e?.setIntegerValueField(.mouseEventClickState, value: 1); e?.post(tap: .cghidEventTap); usleep(60000)
    }
case "glide":
    let (s, e) = (at(2), at(4))
    for i in 0...12 { let f = Double(i) / 12; CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: CGPoint(x: s.x + (e.x - s.x) * f, y: s.y + (e.y - s.y) * f), mouseButton: .left)?.post(tap: .cghidEventTap); usleep(8000) }
case "flick": // x, page y, turning y, ms each way, ms at the turn
    let v = (2...6).map { Double(a[$0])! }; let steps = max(1, Int(v[3] / 8))
    func to(_ y: Double) { CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: CGPoint(x: v[0], y: y), mouseButton: .left)?.post(tap: .cghidEventTap) }
    for i in 0...steps { to(v[1] + (v[2] - v[1]) * Double(i) / Double(steps)); usleep(8000) }
    usleep(useconds_t(v[4] * 1000))
    for i in 0...steps { to(v[2] + (v[1] - v[2]) * Double(i) / Double(steps)); usleep(8000) }
case "hold":
    let (s, e) = (at(2), at(4))
    post(.mouseMoved, s); post(.leftMouseDown, s)
    for i in 1...20 { let f = Double(i) / 20; post(.leftMouseDragged, CGPoint(x: s.x + (e.x - s.x) * f, y: s.y + (e.y - s.y) * f)) }
case "release": post(.leftMouseUp, at(2))
case "wheel":
    post(.mouseMoved, at(2))
    for _ in 0..<10 { CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: Int32(Double(a[4])! / 10), wheel2: 0, wheel3: 0)?.post(tap: .cghidEventTap); usleep(20000) }
case "windows":
    let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
    for w in list { print(w[kCGWindowNumber as String]!, w[kCGWindowOwnerPID as String]!, w[kCGWindowOwnerName as String] ?? "", w[kCGWindowLayer as String]!, w[kCGWindowBounds as String]!) }
    for s in NSScreen.screens { print("screen", s.frame, s.backingScaleFactor) }
    print("may post", CGPreflightPostEventAccess(), "may capture", CGPreflightScreenCaptureAccess())
default: break
}
