import AppKit
import ApplicationServices
let a = CommandLine.arguments
let app = AXUIElementCreateApplication(pid_t(a[1])!)
func get(_ e: AXUIElement, _ k: String) -> CFTypeRef? { var v: CFTypeRef?; AXUIElementCopyAttributeValue(e, k as CFString, &v); return v }
func str(_ e: AXUIElement, _ k: String) -> String { get(e, k) as? String ?? "" }
func kids(_ e: AXUIElement) -> [AXUIElement] { get(e, "AXChildren") as? [AXUIElement] ?? [] }
func walk(_ e: AXUIElement, _ d: Int, _ f: (AXUIElement, Int) -> Void) { f(e, d); if d < 60 { for k in kids(e) where str(k, "AXRole") != "AXMenuBar" { walk(k, d + 1, f) } } }
func frame(_ e: AXUIElement) -> CGRect {
    var p = CGPoint.zero, s = CGSize.zero
    if let v = get(e, "AXPosition") { AXValueGetValue(v as! AXValue, .cgPoint, &p) }
    if let v = get(e, "AXSize") { AXValueGetValue(v as! AXValue, .cgSize, &s) }
    return CGRect(origin: p, size: s)
}
switch a[2] {
case "trusted": print(AXIsProcessTrusted())
case "dump": walk(app, 0) { e, d in let t = [str(e, "AXRole"), str(e, "AXIdentifier"), str(e, "AXDescription"), str(e, "AXTitle")]; if t[1...].contains(where: { !$0.isEmpty }) { print(String(repeating: " ", count: d), t.joined(separator: "|"), frame(e)) } }
case "find": walk(app, 0) { e, _ in if [str(e, "AXIdentifier"), str(e, "AXDescription"), str(e, "AXTitle")].contains(a[3]) { let f = frame(e); print(f.midX, f.midY) } }
case "menu": walk(app, 0) { e, _ in if str(e, "AXRole") == "AXMenuItem" { print("  [\((get(e, "AXEnabled") as? Bool) == true ? "on " : "off")]", str(e, "AXTitle"), "|", str(e, "AXMenuItemCmdChar"), get(e, "AXMenuItemCmdModifiers") as? Int ?? -1) } }
default: break
}
