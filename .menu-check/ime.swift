import Carbon
// ime list | ime enable ID | ime select ID | ime current
func s(_ t: TISInputSource, _ k: CFString) -> String { guard let p = TISGetInputSourceProperty(t, k) else { return "" }; return Unmanaged<CFString>.fromOpaque(p).takeUnretainedValue() as String }
let a = CommandLine.arguments
let all = TISCreateInputSourceList(nil, true).takeRetainedValue() as! [TISInputSource]
switch a[1] {
case "list": for t in all { let i = s(t, kTISPropertyInputSourceID); if i.contains("inputmethod") { print(i) } }
case "current": print(s(TISCopyCurrentKeyboardInputSource().takeRetainedValue(), kTISPropertyInputSourceID))
default:
    guard let t = all.first(where: { s($0, kTISPropertyInputSourceID) == a[2] }) else { print("missing", a[2]); break }
    print(a[1], a[2], a[1] == "enable" ? TISEnableInputSource(t) : TISSelectInputSource(t))
}
