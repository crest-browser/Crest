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
case "focus":
    if let v = get(app, "AXFocusedUIElement") {
        let e = v as! AXUIElement, f = frame(e)
        print(str(e, "AXRole"), "|", [str(e, "AXIdentifier"), str(e, "AXDescription"), str(e, "AXTitle")].filter { !$0.isEmpty }.joined(separator: ","), "| value:", str(e, "AXValue").prefix(90), "| selected:", str(e, "AXSelectedText").prefix(90), "| at", Int(f.minX), Int(f.minY), Int(f.width), Int(f.height))
    } else { print("nothing focused") }
case "trusted": print(AXIsProcessTrusted())
case "dump": walk(app, 0) { e, d in let t = [str(e, "AXRole"), str(e, "AXIdentifier"), str(e, "AXDescription"), str(e, "AXTitle")]; if t[1...].contains(where: { !$0.isEmpty }) { print(String(repeating: " ", count: d), t.joined(separator: "|"), frame(e)) } }
case "find": walk(app, 0) { e, _ in if [str(e, "AXIdentifier"), str(e, "AXDescription"), str(e, "AXTitle"), str(e, "AXRole") == "AXStaticText" ? str(e, "AXValue") : ""].contains(a[3]) { let f = frame(e); print(f.midX, f.midY) } }
case "item": walk(app, 0) { e, _ in if str(e, "AXRole") == "AXMenuItem", str(e, "AXTitle") == a[3] { let f = frame(e); print(f.midX, f.midY) } }
case "state": walk(app, 0) { e, d in
    let role = str(e, "AXRole"), name = [str(e, "AXDescription"), str(e, "AXTitle"), role == "AXTextField" ? "text:" + str(e, "AXValue") : ""].filter { !$0.isEmpty }.joined(separator: "|")
    if ["AXButton", "AXMenuButton", "AXTextField", "AXStaticText", "AXWindow", "AXSheet", "AXPopover", "AXCheckBox"].contains(role), !name.isEmpty || role == "AXStaticText" {
        print("  ", role.dropFirst(2), String((name.isEmpty ? str(e, "AXValue") : name).prefix(70)), (get(e, "AXSelected") as? Bool) == true ? "SELECTED" : "", (get(e, "AXFocused") as? Bool) == true ? "FOCUSED" : "") } }
case "menu": walk(app, 0) { e, _ in if str(e, "AXRole") == "AXMenuItem" { print("  [\((get(e, "AXEnabled") as? Bool) == true ? "on " : "off")]", str(e, "AXTitle"), "|", str(e, "AXMenuItemCmdChar"), get(e, "AXMenuItemCmdModifiers") as? Int ?? -1) } }
case "bar":
    func bar(_ e: AXUIElement, _ path: String) {
        for k in kids(e) {
            let role = str(k, "AXRole"), title = str(k, "AXTitle")
            if role == "AXMenuItem" || role == "AXMenuBarItem" {
                let p = path.isEmpty ? title : path + " > " + title
                if ["Apple", "Services"].contains(title) { continue }
                if role == "AXMenuItem", !title.isEmpty {
                    let on = (get(k, "AXEnabled") as? Bool) == true ? "on " : "off", subs = kids(k).isEmpty ? "" : " >"
                    print("  [\(on)]\(subs) \(p) | \(str(k, "AXMenuItemCmdChar")) \(get(k, "AXMenuItemCmdModifiers") as? Int ?? -1) \(get(k, "AXMenuItemCmdVirtualKey") as? Int ?? -1) \(str(k, "AXMenuItemMarkChar"))")
                }
                bar(k, p)
            } else { bar(k, path) }
        }
    }
    if let b = get(app, "AXMenuBar") { bar(b as! AXUIElement, "") }
case "press":
    var node = get(app, "AXMenuBar") as! AXUIElement
    var found = true
    for name in a[3].components(separatedBy: " > ") {
        let below = kids(node) + kids(node).flatMap { str($0, "AXRole") == "AXMenu" ? kids($0) : [] }
        guard let next = below.first(where: { str($0, "AXTitle") == name }) else { found = false; break }
        node = next
    }
    print(found ? "pressed \(AXUIElementPerformAction(node, "AXPress" as CFString).rawValue)" : "MISSING press \(a[3])")
default: break
}
