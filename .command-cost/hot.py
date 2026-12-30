"""hot.py <sample file> <name> <actions>: main thread ms per action, busy in all and in each named function, counted once per stack."""
import re, sys
WANT = ["menuNeedsUpdate", "validateMenuItem", "reading(of", "CommandReadingsModel", "followContext", "opensExtensions", "popupCycle", "opensPopup", "pinnedActions", "handleShortcut", "menuBarReceives", "performKeyEquivalent", "EncodeBGRASkBitmap", "PNG", "PageActions", "::Pinned", "query<", "crest_app_query", "BrowserCommandPaletteModel", "body.getter", "NSHostingView", "CoreMenuContent", "layoutSubtree", "CA::Transaction"]
IDLE = ("mach_msg", "__psynch", "semaphore_wait", "kevent", "__ulock")
total = idle = 0; count = {}; main = False; stack = []
for line in open(sys.argv[1], errors="replace"):
    m = re.match(r"^\s{4}(\d+) Thread_\w+(.*)", line)
    if m:
        if main: break
        main = "main" in m[2].lower() or "CrBrowserMain" in m[2]; total = int(m[1]) if main else 0; stack = []; continue
    if not main: continue
    m = re.match(r"^([\s+!:|]*)(\d+) (.*?)(\s+\(in |$)", line)
    if not m: continue
    depth, n, name = len(m[1]), int(m[2]), m[3]
    while stack and stack[-1][0] >= depth: stack.pop()
    if name.startswith("mach_msg2_trap") and any("ReceiveNextEvent" in s[1] or "CFRunLoopServiceMachPort" in s[1] for s in stack): idle += n
    for want in WANT:
        if want in name and not any(want in s[1] for s in stack): count[want] = count.get(want, 0) + n
    stack.append((depth, name))
per = 7000 / max(total, 1) / int(sys.argv[3])
print(f"SAMPLE {sys.argv[2]}: BUSY {(total - idle) * per:.1f} ms each;", ", ".join(f"{k} {v * per:.2f}" for k, v in sorted(count.items(), key=lambda x: -x[1])))
