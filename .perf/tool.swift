import AppKit
import CoreGraphics
import Darwin
import ScreenCaptureKit
// Reads what a browser and every helper it answers for has used, and drives it with real key events.
setvbuf(stdout, nil, _IOLBF, 0)
let a = CommandLine.arguments
var tb = mach_timebase_info_data_t(); mach_timebase_info(&tb)
typealias Resp = @convention(c) (pid_t) -> pid_t
let responsible: Resp? = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "responsibility_get_pid_responsible_for_pid").map { unsafeBitCast($0, to: Resp.self) }
func path(_ p: pid_t) -> String { var b = [CChar](repeating: 0, count: 4096); return proc_pidpath(p, &b, 4096) > 0 ? String(cString: b) : NSRunningApplication(processIdentifier: p)?.executableURL?.path ?? "" }  // now and then the kernel no longer knows a running app's path
func pids() -> [pid_t] { var l = [pid_t](repeating: 0, count: 8192); let n = proc_listallpids(&l, Int32(l.count * 4)); return Array(l.prefix(Int(max(n, 0)))).filter { $0 > 0 } }
func parent(_ p: pid_t) -> pid_t { var i = proc_bsdinfo(); return proc_pidinfo(p, PROC_PIDTBSDINFO, 0, &i, Int32(MemoryLayout<proc_bsdinfo>.size)) > 0 ? pid_t(i.pbi_ppid) : 0 }
func procs(_ root: pid_t) {
    var out: [[String: Any]] = []
    // Started from a terminal, an app answers to the terminal, and so do the WebKit processes it starts.
    let answers = responsible?(root) ?? root
    for p in pids() where p == root || responsible?(p) == root || parent(p) == root || (answers != root && responsible?(p) == answers && path(p).contains("com.apple.WebKit")) {
        var r = rusage_info_v6()
        let ok = withUnsafeMutablePointer(to: &r) { $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(p, RUSAGE_INFO_V6, $0) } }
        guard ok == 0 else { continue }
        let ns = Double(r.ri_user_time + r.ri_system_time) * Double(tb.numer) / Double(tb.denom)
        out.append(["pid": p, "name": (path(p) as NSString).lastPathComponent, "cpu": ns / 1e6, "wake": r.ri_pkg_idle_wkups + r.ri_interrupt_wkups, "mem": Double(r.ri_phys_footprint) / 1048576, "peak": Double(r.ri_lifetime_max_phys_footprint) / 1048576, "nj": r.ri_energy_nj, "read": r.ri_diskio_bytesread, "written": r.ri_diskio_byteswritten])
    }
    print(String(data: try! JSONSerialization.data(withJSONObject: out), encoding: .utf8)!)
}
func press(_ code: CGKeyCode, _ flags: CGEventFlags, _ text: String? = nil) {
    for down in [true, false] {
        let e = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down)!
        e.flags = flags
        if let text { let u = Array(text.utf16); e.keyboardSetUnicodeString(stringLength: u.count, unicodeString: u) }
        e.post(tap: .cghidEventTap); usleep(12000)
    }
}
/// Counts the frames in which the screen really changed, and how evenly they came.
final class Frames: NSObject, SCStreamOutput {
    var times: [Double] = []
    func stream(_ stream: SCStream, didOutputSampleBuffer b: CMSampleBuffer, of type: SCStreamOutputType) {
        guard let info = (CMSampleBufferGetSampleAttachmentsArray(b, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]])?.first,
              let raw = info[.status] as? Int, SCFrameStatus(rawValue: raw) == .complete, let at = info[.displayTime] as? UInt64 else { return }
        times.append(Double(at) * Double(tb.numer) / Double(tb.denom) / 1e6)
    }
    static func watch(_ seconds: Double) async throws {
        let all = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        let c = SCStreamConfiguration(); c.width = 640; c.height = 400; c.minimumFrameInterval = CMTime(value: 1, timescale: 120); c.queueDepth = 8; c.showsCursor = false
        let f = Frames(), s = SCStream(filter: SCContentFilter(display: all.displays[0], excludingWindows: []), configuration: c, delegate: nil)
        try s.addStreamOutput(f, type: .screen, sampleHandlerQueue: DispatchQueue(label: "frames")); try await s.startCapture()
        print("watching"); try await Task.sleep(nanoseconds: UInt64(seconds * 1e9)); try await s.stopCapture()
        let gaps = zip(f.times.dropFirst(), f.times).map { $0 - $1 }.filter { $0 < 400 }, moving = gaps.reduce(0, +)
        print(String(format: "{\"frames\":%d,\"moving_ms\":%.0f,\"late_ms\":%.0f,\"over25\":%d,\"over50\":%d,\"over100\":%d,\"worst\":%.0f}", f.times.count, moving, gaps.reduce(0) { $0 + max(0, $1 - 17) }, gaps.filter { $0 > 25 }.count, gaps.filter { $0 > 50 }.count, gaps.filter { $0 > 100 }.count, gaps.max() ?? 0))
    }
}
 /// How long after each step the screen first changed, and when it came to rest before the next step.
extension Frames {
    static func answer(_ steps: [(String, () -> Void)], every: Double) async throws {
        let all = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        let c = SCStreamConfiguration(); c.width = 960; c.height = 600; c.minimumFrameInterval = CMTime(value: 1, timescale: 120); c.queueDepth = 8; c.showsCursor = false
        let f = Frames(), s = SCStream(filter: SCContentFilter(display: all.displays[0], excludingWindows: []), configuration: c, delegate: nil)
        try s.addStreamOutput(f, type: .screen, sampleHandlerQueue: DispatchQueue(label: "frames")); try await s.startCapture(); try await Task.sleep(nanoseconds: 700_000_000)
        let now = { Double(mach_absolute_time()) * Double(tb.numer) / Double(tb.denom) / 1e6 }
        var at: [Double] = []
        for (_, act) in steps { let t = now(); at.append(t); act(); let left = every - (now() - t); if left > 0 { try await Task.sleep(nanoseconds: UInt64(left * 1e6)) } }
        at.append(now()); try await Task.sleep(nanoseconds: 300_000_000); try await s.stopCapture()
        let rows = steps.indices.map { i -> String in
            let own = f.times.filter { $0 > at[i] && $0 < at[i + 1] }
            let first: Double = own.isEmpty ? -1 : own[0] - at[i], last: Double = own.isEmpty ? -1 : own[own.count - 1] - at[i]
            return "[\"\(steps[i].0)\",\(Int(first)),\(Int(last)),\(own.count)]"
        }
        print("[" + rows.joined(separator: ",") + "]")
    }
}
// On a person's own Mac, ONLY names the one app that may receive keys and wheel turns; anything else in front stops them.
let only = ProcessInfo.processInfo.environment["ONLY"].flatMap { pid_t($0) }
func allowed() -> Bool { only == nil || NSWorkspace.shared.frontmostApplication?.processIdentifier == only }
if ["key", "text", "ctrltab", "wheel", "move", "sweep", "click", "rightclick", "answers"].contains(a[1]), !allowed() { print("REFUSED: another app is in front"); exit(3) }
switch a[1] {
case "procs": procs(pid_t(a[2])!)
case "window": // window <path prefix or process id> <seconds>: the time its first real window is on screen
    let end = Date().addingTimeInterval(Double(a[3])!)
    while Date() < end {
        for w in CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? [] {
            guard let b = w[kCGWindowBounds as String] as? [String: Double], b["Width"]! > 400, b["Height"]! > 300, (w[kCGWindowLayer as String] as? Int) == 0,
                  let o = w[kCGWindowOwnerPID as String] as? pid_t, pid_t(a[2]).map({ $0 == o }) ?? path(o).hasPrefix(a[2]) else { continue }
            print(o, Date().timeIntervalSince1970, Int(b["Width"]!), Int(b["Height"]!), Int(b["X"]!), Int(b["Y"]!)); exit(0)
        }
        usleep(4000)
    }
    print("0 0 0 0 0 0")
case "quit": print(NSRunningApplication(processIdentifier: pid_t(a[2])!)?.terminate() ?? false)  // the quit a log-out or an update sends
case "list": // list <path prefix>: every window it has, on screen or not
    for w in CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] ?? [] {
        if let o = w[kCGWindowOwnerPID as String] as? pid_t, path(o).hasPrefix(a[2]) { print("WINDOW", o, w[kCGWindowLayer as String] ?? "", w[kCGWindowIsOnscreen as String] ?? 0, w[kCGWindowAlpha as String] ?? "", w[kCGWindowBounds as String] ?? "") }
    }
case "front": NSRunningApplication(processIdentifier: pid_t(a[2])!)?.activate(options: [.activateAllWindows]); usleep(500000); print("front", NSWorkspace.shared.frontmostApplication?.localizedName ?? "?", NSWorkspace.shared.frontmostApplication?.processIdentifier ?? 0)
case "hide": print("hide", NSRunningApplication(processIdentifier: pid_t(a[2])!)?.hide() ?? false)
case "key": press(CGKeyCode(a[2])!, a.count > 3 ? CGEventFlags(rawValue: a[3].split(separator: ",").reduce(0) { $0 | ["cmd": CGEventFlags.maskCommand, "shift": .maskShift, "ctrl": .maskControl, "alt": .maskAlternate][String($1)]!.rawValue }) : [])
case "ctrltab": // a real tap: Control goes down, Tab is pressed, Control comes up
    let src = CGEventSource(stateID: .hidSystemState)
    for (code, down) in [(59, true), (48, true), (48, false), (59, false)] as [(CGKeyCode, Bool)] {
        let e = CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: down)!
        e.flags = code == 59 && !down ? [] : .maskControl; e.post(tap: .cghidEventTap); usleep(20000)
    }
case "text": for c in a[2] { guard allowed() else { exit(3) }; press(0, [], String(c)) }
case "move": CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: CGPoint(x: Double(a[2])!, y: Double(a[3])!), mouseButton: .left)?.post(tap: .cghidEventTap)
case "wheel": for _ in 0..<Int(a[2])! { CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: Int32(a[3])!, wheel2: 0, wheel3: 0)?.post(tap: .cghidEventTap); usleep(16000) }
case "sweep": // sweep x0 y0 x1 y1 steps
    let v = a[2...5].map { Double($0)! }, n = Int(a[6])!
    for i in 0...n { let k = Double(i) / Double(n); CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: CGPoint(x: v[0] + (v[2] - v[0]) * k, y: v[1] + (v[3] - v[1]) * k), mouseButton: .left)?.post(tap: .cghidEventTap); usleep(16000) }
case "rightclick":
    let q = CGPoint(x: Double(a[2])!, y: Double(a[3])!)
    for t in [CGEventType.rightMouseDown, .rightMouseUp] { CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: q, mouseButton: .right)?.post(tap: .cghidEventTap); usleep(60000) }
case "click":
    let p = CGPoint(x: Double(a[2])!, y: Double(a[3])!)
    for t in [CGEventType.leftMouseDown, .leftMouseUp] { CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: p, mouseButton: .left)?.post(tap: .cghidEventTap); usleep(60000) }
case "frames": _ = NSApplication.shared; let gate = DispatchSemaphore(value: 0); Task.detached { do { try await Frames.watch(Double(a[2])!) } catch { print("ERROR frames", error) }; gate.signal() }; while gate.wait(timeout: .now()) != .success { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }
case "answers": // answers <milliseconds between steps> <step>...: a letter, or T, V, X, A for Command with that letter, E for Escape
    let codes: [Character: CGKeyCode] = ["T": 17, "V": 9, "A": 0, "L": 37]
    let steps = a[3...].map { word -> (String, () -> Void) in
        let c = Character(word); if c == "E" { return ("escape", { press(53, []) }) }; if c == "R" { return ("return", { press(36, []) }) }
        if c == "-" { return ("rest", {}) }
        if let code = codes[c] { return ("cmd" + word, { press(code, .maskCommand) }) }
        return (word, { press(0, [], word) })
    }
    _ = NSApplication.shared; let gate = DispatchSemaphore(value: 0); let pace = Double(a[2])!
    Task.detached { do { try await Frames.answer(steps, every: pace) } catch { print("ERROR answers", error) }; gate.signal() }
    while gate.wait(timeout: .now()) != .success { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }
default: break
}
