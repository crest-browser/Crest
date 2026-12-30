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
case "focus": // where the keyboard is: role|name|text|what is selected
    if let v = get(app, "AXFocusedUIElement") { let e = v as! AXUIElement; print([str(e, "AXRole"), str(e, "AXIdentifier") + str(e, "AXDescription"), str(e, "AXValue"), str(e, "AXSelectedText")].joined(separator: "|")) } else { print("nothing") }
case "focusat": if let v = get(app, "AXFocusedUIElement") { let f = frame(v as! AXUIElement); print(f.minX, f.midY, f.width) }
case "trusted": print(AXIsProcessTrusted())
case "dump": walk(app, 0) { e, d in let t = [str(e, "AXRole"), str(e, "AXIdentifier"), str(e, "AXDescription"), str(e, "AXTitle")]; if t[1...].contains(where: { !$0.isEmpty }) { print(String(repeating: " ", count: d), t.joined(separator: "|"), frame(e)) } }
case "find": walk(app, 0) { e, _ in if [str(e, "AXIdentifier"), str(e, "AXDescription"), str(e, "AXTitle"), str(e, "AXRole") == "AXStaticText" ? str(e, "AXValue") : ""].contains(a[3]) { let f = frame(e); print(f.midX, f.midY) } }
case "item": walk(app, 0) { e, _ in if str(e, "AXRole") == "AXMenuItem", str(e, "AXTitle") == a[3] { let f = frame(e); print(f.midX, f.midY) } }
case "state": walk(app, 0) { e, d in
    let role = str(e, "AXRole"), name = [str(e, "AXDescription"), str(e, "AXTitle"), role == "AXTextField" ? "text:" + str(e, "AXValue") : ""].filter { !$0.isEmpty }.joined(separator: "|")
    if ["AXButton", "AXMenuButton", "AXTextField", "AXStaticText", "AXWindow", "AXSheet", "AXPopover", "AXCheckBox"].contains(role), !name.isEmpty || role == "AXStaticText" {
        print("  ", role.dropFirst(2), String((name.isEmpty ? str(e, "AXValue") : name).prefix(70)), (get(e, "AXSelected") as? Bool) == true ? "SELECTED" : "", (get(e, "AXFocused") as? Bool) == true ? "FOCUSED" : "") } }
case "menu": walk(app, 0) { e, _ in if str(e, "AXRole") == "AXMenuItem" { print("  [\((get(e, "AXEnabled") as? Bool) == true ? "on " : "off")]", str(e, "AXTitle"), "|", str(e, "AXMenuItemCmdChar"), get(e, "AXMenuItemCmdModifiers") as? Int ?? -1) } }
case "switches": walk(app, 0) { e, _ in if ["AXCheckBox", "AXSwitch"].contains(str(e, "AXRole")) || str(e, "AXSubrole") == "AXSwitch" { let on = (get(e, "AXValue") as? NSNumber)?.intValue ?? -1; if on == 0 { AXUIElementPerformAction(e, "AXPress" as CFString); usleep(600_000) }; print("  switch", str(e, "AXIdentifier"), str(e, "AXTitle"), str(e, "AXDescription"), "was", on, frame(e)) } }
case "press": walk(app, 0) { e, _ in if str(e, "AXRole") == "AXButton", [str(e, "AXTitle"), str(e, "AXDescription")].contains(a[3]) { print("pressed", a[3], AXUIElementPerformAction(e, "AXPress" as CFString).rawValue) } }
default: break
}
