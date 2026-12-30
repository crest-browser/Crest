"""tree.py <sample file>: busy leaves and the busiest path of each thread, waiting left out."""
import re, sys
IDLE = ("mach_msg", "kevent", "__psynch", "semaphore", "__workq", "__select", "poll", "start_wqthread", "__ulock", "read", "__sigsuspend", "nanosleep")
thread = ""; rows = []; body = False
for line in open(sys.argv[1], errors="replace"):
    if line.startswith("Call graph"): body = True; continue
    if line.startswith("Total number"): break
    if not body: continue
    m = re.match(r"^\s{4}(\d+) (Thread_.*)", line)
    if m: thread = m[2].strip()[:60]; total = int(m[1]); stack = []; continue
    m = re.match(r"^([\s+!:|]*)(\d+) (.*?)(\s+\(in ([^)]*)\).*|$)", line)
    if not m or not thread: continue
    rows.append((thread, len(m[1]), int(m[2]), m[3][:110], m[5] or ""))
out = {}; busy_main = {}
for i, (t, d, n, f, lib) in enumerate(rows):
    kids = 0; j = i + 1; kd = None
    while j < len(rows) and rows[j][0] == t and rows[j][1] > d:
        kd = kd or rows[j][1]
        if rows[j][1] == kd: kids += rows[j][2]
        j += 1
    own = n - kids
    if own > 0 and not any(f.startswith(x) or x in f[:24] for x in IDLE):
        path = []; dd = d
        for k in range(i - 1, -1, -1):
            if rows[k][0] != t: break
            if rows[k][1] < dd: dd = rows[k][1]; path.append(rows[k][3][:70])
        key = (t.split(":")[-1][:30], " < ".join([f[:70]] + [p for p in path if re.search("Crest|crest|Browser|SwiftUI|NSView|CA|Timer|timer|Task", p)][:10])); out[key] = out.get(key, 0) + own
        if "main" in t.lower(): busy_main[f] = busy_main.get(f, 0) + own
whole = {}
for l in open(sys.argv[1], errors="replace"):
    m = re.match(r"^\s{4}(\d+) (Thread_.*)", l)
    if m and "main" in m[2].lower(): whole["total"] = int(m[1])
import json
whole["busy"] = sum(busy_main.values()); print("MAIN", json.dumps(whole))
# what each named function of ours holds on the main thread, once per stack
hold = {}; stack = []
for t, d, n, f, lib in rows:
    if stack and stack[0][2] != t: stack = []
    while stack and stack[-1][0] >= d: stack.pop()
    if "main" in t.lower() and ("Crest" in lib or "crest" in f.lower() or "Chromium" in lib) and f[:90] not in [s[1] for s in stack]: hold[f[:90]] = hold.get(f[:90], 0) + n
    stack.append((d, f[:90], t))
print("  HOLDS"); [print(f"  {n:5d} [holds] {f}") for f, n in sorted(hold.items(), key=lambda x: -x[1])[:45]]
for (t, p), n in sorted(out.items(), key=lambda x: -x[1])[:int(sys.argv[2]) if len(sys.argv) > 2 else 22]: print(f"  {n:5d} [{t}] {p[:620]}")
