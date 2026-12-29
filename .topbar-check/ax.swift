import AppKit
import ApplicationServices
// Prints every element whose label holds the given words, with its value and frame.
let app = AXUIElementCreateApplication(pid_t(CommandLine.arguments[1])!)
let wanted = CommandLine.arguments[2]
func get(_ e: AXUIElement, _ k: String) -> CFTypeRef? { var v: CFTypeRef?; AXUIElementCopyAttributeValue(e, k as CFString, &v); return v }
let wantedAction = CommandLine.arguments.count > 3 ? CommandLine.arguments[3] : nil
func walk(_ e: AXUIElement, _ d: Int) {
    let label = [get(e, "AXDescription") as? String ?? "", get(e, "AXTitle") as? String ?? ""].joined(separator: "|")
    if label.contains(wanted) {
        var p = CGPoint.zero, s = CGSize.zero
        if let v = get(e, "AXPosition") { AXValueGetValue(v as! AXValue, .cgPoint, &p) }
        if let v = get(e, "AXSize") { AXValueGetValue(v as! AXValue, .cgSize, &s) }
        print(label, "value:", get(e, "AXValue") ?? "none" as CFString, "frame:", p.x, p.y, s.width, s.height)
    }
    if let wantedAction, label.contains(wanted) {
        var names: CFArray?; AXUIElementCopyActionNames(e, &names)
        for name in names as? [String] ?? [] where name.contains(wantedAction) {
            print("performing", AXUIElementPerformAction(e, name as CFString).rawValue); exit(0)
        }
    }
    if d < 60 { for k in get(e, "AXChildren") as? [AXUIElement] ?? [] { walk(k, d + 1) } }
}
walk(app, 0)
