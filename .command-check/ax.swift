import AppKit
import ApplicationServices
let a = CommandLine.arguments
let app = AXUIElementCreateApplication(pid_t(a[1])!)
func get(_ e: AXUIElement, _ k: String) -> CFTypeRef? { var v: CFTypeRef?; AXUIElementCopyAttributeValue(e, k as CFString, &v); return v }
func str(_ e: AXUIElement, _ k: String) -> String { get(e, k) as? String ?? "" }
func kids(_ e: AXUIElement) -> [AXUIElement] { get(e, "AXChildren") as? [AXUIElement] ?? [] }
func url(_ e: AXUIElement) -> String { (get(e, "AXURL") as? URL)?.absoluteString ?? "" }
func state(_ e: AXUIElement, _ d: Int) {
    let role = str(e, "AXRole")
    if role == "AXMenuBar" { return }
    if role == "AXWebArea" { print("PAGE", url(e)); return }
    if role == "AXWindow" { print("WINDOW", str(e, "AXSubrole"), str(e, "AXTitle")) }
    let t = [str(e, "AXIdentifier"), str(e, "AXDescription"), str(e, "AXTitle"), role == "AXStaticText" || role == "AXTextField" ? str(e, "AXValue") : ""].filter { !$0.isEmpty }
    if !t.isEmpty { print(role, t.joined(separator: "|")) }
    if d < 60 { for k in kids(e) { state(k, d + 1) } }
}
func menu(_ e: AXUIElement, _ path: String) {
    for k in kids(e) {
        let role = str(k, "AXRole"), title = str(k, "AXTitle")
        if role == "AXMenu" { menu(k, path); continue }
        if path.isEmpty { if ["Apple", "Edit", "Window", "Help", "Services"].contains(title) { continue }; menu(k, title); continue }
        print("\(path) > \(title.isEmpty ? "---" : title) | \((get(k, "AXEnabled") as? Bool) == true ? "on" : "off") | \(str(k, "AXMenuItemMarkChar")) | \(str(k, "AXMenuItemCmdChar")) \(get(k, "AXMenuItemCmdModifiers") as? Int ?? -1) \(get(k, "AXMenuItemCmdVirtualKey") as? Int ?? -1)")
        if path.filter({ $0 == ">" }).count < 1 { menu(k, "\(path) > \(title)") }
    }
}
switch a[2] {
case "trusted": print(AXIsProcessTrusted())
case "state": state(app, 0)
case "menubar": if let bar = get(app, "AXMenuBar") { menu(bar as! AXUIElement, "") }
default: break
}
