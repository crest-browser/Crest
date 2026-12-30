import AppKit
import ApplicationServices
// size <pid> <width> <height>: the app's first window at the top left, this large
let a = CommandLine.arguments, app = AXUIElementCreateApplication(pid_t(a[1])!)
var v: CFTypeRef?; AXUIElementCopyAttributeValue(app, "AXWindows" as CFString, &v)
guard let w = (v as? [AXUIElement])?.first else { print("no window; trusted", AXIsProcessTrusted()); exit(1) }
var p = CGPoint(x: 0, y: 32), s = CGSize(width: Double(a[2])!, height: Double(a[3])!)
print("size", AXUIElementSetAttributeValue(w, "AXPosition" as CFString, AXValueCreate(.cgPoint, &p)!).rawValue, AXUIElementSetAttributeValue(w, "AXSize" as CFString, AXValueCreate(.cgSize, &s)!).rawValue)
