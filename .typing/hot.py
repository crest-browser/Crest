"""hot.py <7 second sample file> <name> <keys typed>: how much of the main thread each named function holds, counted once per stack."""
import re, sys
WANT = ["menuNeedsUpdate", "refreshTitles", "refreshBindings", "refreshApplicationItems", "refreshOffers", "refreshEngineMoves", "validateMenuItem", "reading(of", "pageFacts", "popupCycle", "opensExtensions", "handleShortcut", "menuBarReceives", "performKeyEquivalent", "PNG", "PageActions", "Pinned", "refreshNavigationState", "stateChanged", "query<", "crest_core", "observeReadModel", "body.getter", "layout", "mach_msg"]
total = 0; count = {}; main = False; stack = []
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
    for want in WANT:
        if want in name and not any(want in s[1] for s in stack): count[want] = count.get(want, 0) + n
    stack.append((depth, name))
per = 7000 / max(total, 1) / int(sys.argv[3])
print(f"SAMPLE {sys.argv[2]}, main thread ms per key:", ", ".join(f"{k} {v * per:.2f}" for k, v in sorted(count.items(), key=lambda x: -x[1])))
