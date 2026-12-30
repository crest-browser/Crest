"""soak.py: does a browser's memory grow with use, and does it come back? Everything it opens is made up.
Env: APPS ENGINES LIBS as in perf.py, PARTS "tabs move spaces quick peek leave", SCALE, LEAVE (minutes)"""
import os, subprocess, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from perf import *
import perf
S = float(E("SCALE", "1")); T0 = time.time()
def read(app, part, done, wait=20):
    time.sleep(wait); p = total(app.pid); pages = [x["mem"] for x in p if short(x["name"]) == "page"]
    own = next((x for x in p if x["pid"] == app.pid), {"mem": 0, "cpu": 0})
    say("MEM", app=app.label, part=part, done=done, minute=round((time.time() - T0) / 60, 1), all=round(add(p, "mem")), app_mb=round(own["mem"], 1), by=group(p), pages=len(pages), processes=len(p), loaded=seen(), windows=tool("windows", app.pid), app_cpu_s=round(own["cpu"] / 1000, 1))
    return own["mem"]
def lived(space_id, visits, archived):
    """History and archived tabs as years of use leave them."""
    import random, uuid
    r = random.Random(space_id); new = lambda: str(uuid.UUID(int=r.getrandbits(128), version=4)).upper(); words = "river stone cloud garden window letter market bridge summer paper winter candle forest engine harbor".split()
    say_ = lambda n: " ".join(r.choice(words) for _ in range(n)); now = time.time() - 978307200
    v = [{"id": new(), "url": f"https://site{r.randrange(400)}.example.com/{say_(3).replace(' ', '/')}/{i}?ref={r.getrandbits(80):x}", "title": say_(8).capitalize(), "firstVisitedAt": now - i * 600 - 90000, "lastVisitedAt": now - i * 600, "visitCount": 1 + i % 7} for i in range(visits)]
    t = [{"tab": {"id": {"rawValue": new()}, "title": say_(7).capitalize(), "url": f"https://site{r.randrange(400)}.example.com/{say_(4).replace(' ', '/')}/{i}", "symbol": "globe", "faviconURL": f"https://site{r.randrange(400)}.example.com/favicon.ico", "placement": "current", "lastActivatedAt": now - i * 900, "positionModifiedAt": now - i * 900, "titleModifiedAt": now - i * 900, "keepsPageLoaded": False}, "archivedAt": now - i * 900, "reason": "closed"} for i in range(archived)]
    return v, t
def more_spaces(app, extra, visits=0, archived=0):
    """More Spaces beside the library's one, each with as much history and as many archived tabs."""
    import copy, json, sqlite3, uuid
    if not app.crest: return
    def another(space, n):
        o = copy.deepcopy(space); o["id"] = {"rawValue": str(uuid.uuid4()).upper()}; o["profile"]["id"] = str(uuid.uuid4()).upper(); o["name"] = f"Extra {n}"
        for k in ("tabs", "folders", "splitGroups", "archivedTabs", "history"):
            if k in o: o[k] = []
        return o
    old = app.dir + "/session.sqlite"; put = lambda x: json.dumps(x, separators=(",", ":")).encode()
    if os.path.exists(old):
        c = sqlite3.connect(old); d = json.loads(c.execute("select data from checkpoint where part='core'").fetchone()[0]); d["spaces"] += [another(d["spaces"][0], n + 1) for n in range(extra)]
        for s in d["spaces"]:
            v, t = lived(s["id"]["rawValue"], visits, archived); s["archivedTabs"] = t; c.execute("insert or replace into checkpoint(part, data) values(?,?)", ("history." + s["id"]["rawValue"], put(v)))
        c.execute("update checkpoint set data=? where part='core'", (put(d),))
    else:
        c = sqlite3.connect(app.dir + "/Library/spaces.sqlite"); place, uploads, data = c.execute("select place, uploads, data from library_entry where kind='space'").fetchone(); spaces = [json.loads(data)]
        row = "insert into library_entry(kind, space, key, place, uploads, data) values(?,?,?,?,?,?)"
        for n in range(extra): o = another(spaces[0], n + 1); spaces.append(o); c.execute(row, ("space", "", o["id"]["rawValue"], place + (n + 1) * 1048576, uploads, put(o)))
        h = sqlite3.connect(app.dir + "/Library/history.sqlite"); a = sqlite3.connect(app.dir + "/Library/archive.sqlite")
        for s in spaces:
            i = s["id"]["rawValue"]; v, t = lived(i, visits, archived)
            h.executemany(row, [("visit", i, x["id"], (n + 1) * 1048576, 0, put(x)) for n, x in enumerate(v)]); a.executemany(row, [("archived_tab", i, x["tab"]["id"]["rawValue"], (n + 1) * 1048576, 0, put(x)) for n, x in enumerate(t)])
        h.commit(); h.close(); a.commit(); a.close()
    c.commit(); c.close(); print("SPACES", extra + 1, "visits", visits, "archived", archived, flush=True)
def library(app):
    """What the library on disk holds, to see that the seed was taken."""
    print("LIBRARY", sh("bash", "-c", f"cd '{app.dir}'; ls -l . Library 2>/dev/null | awk '{{print $5, $9}}'; for f in Library/*.sqlite; do sqlite3 $f 'select kind, count(*) from library_entry group by kind' 2>/dev/null; done; sqlite3 session.sqlite 'select part, length(data) from checkpoint' 2>/dev/null | head -20"), flush=True)
def detail(app, name):
    look(app)
    f = sh("sudo", "vmmap", "-summary", str(app.pid), timeout=120); i = f.find("REGION TYPE"); print("VMMAP", name, flush=True); print("\n".join(l for l in f[max(0, i - 300):].splitlines() if l.strip())[:6500], flush=True)
    h = sh("sudo", "heap", "-s", str(app.pid), timeout=180); print("HEAP", name, flush=True); print("\n".join(h.splitlines()[:75])[:7500], flush=True)
def leaks(app):
    o = sh("sudo", "leaks", "--nostacks", str(app.pid), timeout=240); print("LEAKS", flush=True); print(o[:3000], flush=True)
def rounds(app, part, n, every, one, after=None):
    n = max(1, int(n * S)); every = max(1, int(every * S))
    for i in range(n):
        if not sh("ps", "-p", str(app.pid), "-o", "pid="): say("GONE", app=app.label, part=part, done=i); return False
        if i % 10 == 0: app.front()
        one(i)
        if i == 1: shot(f"{part}-{app.name}")
        if (i + 1) % every == 0: read(app, part, i + 1)
    return True
def soak(app):
    app.renew(); app.start()
    if not app.pid: say("NOWINDOW", app=app.label); shot("nowindow-" + app.name); return
    if E("SCREEN"):
        read(app, "small window", 0, 25); sw, sh_ = map(int, E("SCREEN").split("x")); print("SIZE", sh(W + "/size", str(app.pid), str(sw), str(sh_ - 40)), flush=True); time.sleep(3)
        box = tool("window", app.pid, 5).split(); app.box = tuple(float(v) for v in (box[4], box[5], box[2], box[3])); print("BOX", app.box, flush=True)
    app.front(); x, y, w, h = app.box; mid = (x + w * .6, y + h * .6); tool("move", *mid); time.sleep(40); read(app, "start", 0); shot("start-" + app.name)
    app.go("127.0.0.1:8123/a/0?anchor"); time.sleep(3); read(app, "one tab", 0); 
    if E("DETAIL", "1") == "1": detail(app, "start")
    def tab(i): app.go(f"127.0.0.1:8123/a/{i % 10}?t{i}"); time.sleep(1.3); tool("key", 13, "cmd"); time.sleep(.5)
    def move(i): tool("key", 37, "cmd"); time.sleep(.5); app.go(f"127.0.0.1:8123/a/{i % 10}?m{i}", tab=False); time.sleep(1.1)
    def space(i): tool("key", 124 if i % 4 < 2 else 123, "cmd,alt"); time.sleep(.7)
    def quick(i): tool("key", 45, "cmd,alt,shift"); time.sleep(1.3); app.go(f"127.0.0.1:8123/a/{i % 10}?q{i}", tab=False); time.sleep(1.5); (shot("quick-open-" + app.name) if i == 1 else None); tool("key", 13, "cmd"); time.sleep(.7)
    def peek(i): tool("tap", *mid, "alt"); time.sleep(1.6); (shot("peek-open-" + app.name) if i == 1 else None); tool("key", 13, "cmd"); time.sleep(.8)
    for part in E("PARTS", "tabs move spaces quick peek leave tabs2").split():
        print("PART", part, app.label, flush=True)
        if part.startswith("tabs"): ok = rounds(app, part, 100, 25, tab)
        elif part == "move": ok = rounds(app, part, 100, 25, move)
        elif part == "spaces":
            for i in range(3): app.go(f"127.0.0.1:8123/a/{i}?s"); time.sleep(2); shot(f"space{i}-" + app.name); space(0)
            space(2); space(2); space(2); ok = rounds(app, part, 160, 80, space)
        elif part == "quick": ok = rounds(app, part, 50, 25, quick)
        elif part == "peek": app.front(); app.go("127.0.0.1:8123/link"); time.sleep(3); ok = rounds(app, part, 50, 25, peek); tool("key", 13, "cmd")
        elif part == "leave":
            for i in range(12): app.go(f"127.0.0.1:8123/a/{i % 10}?l{i}"); time.sleep(1.8)
            tool("move", *mid); read(app, "12 tabs", 0)
            for k in range(max(1, int(float(E("LEAVE", "10")) * S / 2))): read(app, "left alone", (k + 1) * 2, 120)
            shot("left-" + app.name); app.front()
            for i in range(12): tool("key", 13, "cmd"); time.sleep(.7)
            read(app, "12 closed", 12, 30); ok = True
        elif part == "windows":  # more windows, each at full size with a page, then closed again
            for i in range(3):
                tool("key", 45, "cmd"); time.sleep(3)
                if E("SCREEN"): sh(W + "/size", str(app.pid), str(sw), str(sh_ - 40)); time.sleep(1)
                app.go(f"127.0.0.1:8123/a/{i + 3}?w{i}"); time.sleep(3); read(app, "windows", i + 2)
            shot("windows-" + app.name); detail(app, "windows"); before = seen(); app.stop(); app.start(); app.front()
            read(app, "restarted, 10 s", 0, 8); read(app, "restarted, 30 s", 0, 20); read(app, "restarted, 90 s", seen() - before, 60); shot("again-" + app.name); app.front()
            for i in range(3): tool("key", 13, "cmd,shift"); time.sleep(1.5)
            read(app, "3 windows closed", 0, 30); shot("closed-" + app.name); ok = True
        elif part == "many":  # the same number of loaded tabs in every version, then what a restart brings back
            n = int(E("MANY", "60"))
            for i in range(n):
                app.go(f"127.0.0.1:8123/a/{i % 10}?n{i}"); time.sleep(1)
                if (i + 1) % 20 == 0: read(app, "many", i + 1)
            detail(app, "many"); shot("many-" + app.name); before = seen(); app.stop(); app.start(); app.front()
            read(app, "restarted, 10 s", 0, 8); read(app, "restarted, 30 s", 0, 20); read(app, "restarted, 90 s", seen() - before, 60); shot("restarted-" + app.name); detail(app, "restarted"); ok = True
        if not ok: break
    shot("end-" + app.name)
    if sh("ps", "-p", str(app.pid), "-o", "pid="):
        read(app, "end, 2 minutes later", 0, 120 * min(1, S + .2))
        if E("DETAIL", "1") == "1": detail(app, "end"); leaks(app)
        app.stop()
    library(app)
    print(sh("bash", "-c", "ls ~/Library/Logs/DiagnosticReports /Library/Logs/DiagnosticReports | grep -iE 'crest|jetsam' | head"), flush=True)
def look(app):
    """Where the app's own memory is, by region."""
    f = sh("sudo", "footprint", "-p", str(app.pid), timeout=90); print("FOOTPRINT", flush=True); print("\n".join(f.splitlines()[:40]), flush=True)
def run():
    subprocess.run(["swiftc", "-O", "-o", TOOL, HERE + "/tool.swift"], check=True); open(LOG, "w").close(); site = subprocess.Popen([sys.executable, HERE + "/site.py", LOG], stderr=subprocess.DEVNULL)
    if E("SCREEN"):
        subprocess.run(["clang", "-fobjc-arc", "-framework", "AppKit", "-o", W + "/screen", HERE + "/screen.m"], check=True); subprocess.run(["swiftc", "-O", "-o", W + "/size", HERE + "/size.swift"], check=True)
        screen = subprocess.Popen([W + "/screen", *E("SCREEN").split("x")], stdout=subprocess.PIPE, text=True); print(screen.stdout.readline(), screen.stdout.readline(), flush=True); time.sleep(3)
    say("MACHINE", os=sh("sw_vers", "-productVersion"), cores=sh("sysctl", "-n", "hw.ncpu"), mem=sh("sysctl", "-n", "hw.memsize"))
    for a in [App(t, e, l) for l in E("LIBS", "s25").split() for e in E("ENGINES", "chromium").split() for t in E("APPS", "v0.14.0").split()]:
        a.install(); a.prepare(); more_spaces(a, 4, 5000, 1500) if E('LIVED') else more_spaces(a, 2) if 'spaces' in E('PARTS', 'spaces') else None; a.start(); time.sleep(30)
        if a.pid: a.stop()
        a.keep(); say("VERSION", app=a.label, version=sh("defaults", "read", a.path + "/Contents/Info", "CFBundleShortVersionString"))
        try: soak(a)
        except Exception as x: say("ERROR", app=a.label, error=repr(x))
    site.kill(); print("DONE", flush=True)
run()
