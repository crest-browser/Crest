"""perf.py resources|bench: compares browsers on one machine. Everything it opens is made up.
Env: APPS "tag tag safari chrome", ENGINES, LIBS, ROUNDS, TESTS, BLOCKING (balanced|off)"""
import hashlib, json, os, plistlib, shutil, sqlite3, subprocess, sys, tarfile, time
HERE = os.path.dirname(os.path.abspath(__file__)); W = os.environ.get("RUNNER_TEMP", "/tmp") + "/w"; os.makedirs(W, exist_ok=True); HOME = os.path.expanduser("~")
TOOL = W + "/tool"; LOG = W + "/site.log"; E = os.environ.get
def sh(*c, **k):
    try: return subprocess.run(c, capture_output=True, text=True, timeout=k.pop("timeout", 90), **({} if "input" in k else {"stdin": subprocess.DEVNULL}), **k).stdout.strip()
    except subprocess.TimeoutExpired: print("ERROR timed out:", *map(str, c[:4]), flush=True); return ""
def tool(*c): return sh(TOOL, *map(str, c))
def say(kind, **k): print(kind, json.dumps(k), flush=True)
def shot(name):
    if E("SHOTS", "1") != "1": return
    sh("screencapture", "-x", f"{W}/{name}.png"); sh("sips", "-Z", "900", "-s", "format", "jpeg", "-s", "formatOptions", "40", f"{W}/{name}.png", "--out", f"{W}/{name}.jpg")
    if os.path.exists(f"{W}/{name}.jpg"):
        import base64; print("SHOT", name, base64.b64encode(open(f"{W}/{name}.jpg", "rb").read()).decode(), flush=True)
def total(pid):
    p = json.loads(tool("procs", pid) or "[]"); return p
def add(p, key): return sum(x[key] for x in p)
def used(before, after):
    old = {x["pid"]: x for x in before}; out = {}
    for x in after:
        o = old.get(x["pid"], {"cpu": 0, "wake": 0, "nj": 0, "written": 0}); n = short(x["name"]); r = out.setdefault(n, [0, 0, 0, 0])
        for i, k in enumerate(("cpu", "wake", "nj", "written")): r[i] += x[k] - o[k]
    return out
def short(n):
    for k, v in (("WebContent", "page"), ("Renderer", "page"), ("GPU", "gpu"), ("Networking", "net"), ("Helper", "helper")):
        if k in n: return v
    return "app"
class App:
    def __init__(self, tag, engine, lib):
        self.tag, self.engine, self.lib = tag, engine, lib; self.pid = 0; self.crest = tag not in ("safari", "chrome")
        self.label = f"{tag}/{engine}/{lib}" if self.crest else tag
        if tag == "safari": self.path = "/Applications/Safari.app"
        elif tag == "chrome": self.path = "/Applications/Google Chrome.app"
        elif tag.startswith("/"): self.path = tag  # an app already on this Mac
        else: self.path = f"{W}/apps/{tag}/Crest.app"
        self.lib, _, ext = lib.partition("+"); self.extra = ["--load-extension=" + ",".join(f"{HERE}/{ext}/{x}" for x in sorted(os.listdir(f"{HERE}/{ext}"))), "--disable-features=DisableLoadExtensionCommandLineSwitch"] if ext else []
        self.name = f"perf-{tag}-{engine}-{lib}".replace(".", "-").replace("/", "-").replace(" ", "-").replace("+", "-").replace("development-", "d").replace("-2026-12-30-", "-"); self.dir = f"{HOME}/Library/Application Support/Crest/ControlPlane/Isolated/{hashlib.sha256(self.name.encode()).hexdigest()}"
    def install(self):
        if not self.crest or os.path.exists(self.path): return
        d = f"{W}/apps/{self.tag}"; os.makedirs(d); 
        if os.path.exists(f"{W}/built/{self.tag}.zip"): sh("ditto", "-x", "-k", f"{W}/built/{self.tag}.zip", d); [os.rename(f"{d}/{x}", self.path) for x in os.listdir(d) if x.endswith(".app") and x != "Crest.app"]; return
        if self.tag in ("fixed", "next") and E(run := "BUILT_RUN" if self.tag == "fixed" else "NEXT_RUN"):
            subprocess.run(["gh", "run", "download", E(run), "-n", E("BUILT_NAME", "chromium-fixed"), "--dir", d], check=True); [sh("ditto", "-x", "-k", f"{d}/{x}", d, timeout=400) for x in os.listdir(d) if x.endswith(".zip")]
            [os.rename(f"{d}/{x}", self.path) for x in os.listdir(d) if x.endswith(".app")]; return
        subprocess.run(["gh", "release", "download", self.tag, "--dir", d, "--pattern", "Installer-*.dmg"], check=True)
        dmg = [x for x in os.listdir(d) if x.endswith(".dmg")][0]; os.makedirs(d + "/m")
        sh("hdiutil", "attach", "-nobrowse", "-readonly", "-quiet", "-mountpoint", d + "/m", f"{d}/{dmg}"); sh("ditto", d + "/m/Crest.app", self.path, timeout=400); sh("hdiutil", "detach", "-quiet", d + "/m"); os.remove(f"{d}/{dmg}")
        if E("PROFILE"): sh("gh", "release", "download", self.tag, "--dir", d, "--pattern", "Debug-Symbols-*.zip", timeout=300); [sh("ditto", "-x", "-k", f"{d}/{z}", f"{d}/sym") for z in os.listdir(d) if z.endswith(".zip")]; print("SYMBOLS", sh("find", f"{d}/sym", "-name", "*.dSYM")[:900]); [shutil.move(x, d) for x in sh("find", f"{d}/sym", "-name", "*.dSYM", "-prune").splitlines()]
    def prepare(self):
        if self.tag == "chrome" and E("CI"): sh("xattr", "-dr", "com.apple.quarantine", self.path)  # macOS asks about a downloaded app, which nobody can answer here
        if not self.crest: return
        old = self.tag in ("v0.12.0", "v0.13.8", "v0.14.0"); shutil.rmtree(self.dir, ignore_errors=True); os.makedirs(self.dir)
        made = self.lib.startswith("jl"); up = E("UP") or made
        tarfile.open(f"{HERE}/{'s25' if made else self.lib}{'-0.14.0' if old or up else ''}.txz").extractall(self.dir)
        if made: made_up(self.dir + "/session.sqlite", int(self.lib[2:] or 5000))
        c = sqlite3.connect(self.dir + ("/session.sqlite" if old or up else "/Library/device.sqlite")); c.execute("delete from device_engine"); c.execute("insert into device_engine(id,engine) values(0,?)", (self.engine.lower(),))  # an unknown name, such as "webKit", quietly leaves Chromium
        if E("BLOCKING"): c.execute("delete from device_content_blocking"); c.execute("insert into device_content_blocking(id,level) values(0,?)", (E("BLOCKING"),))
        c.commit(); c.close(); sh("defaults", "write", "com.pauldavis.crest.isolated." + self.name, "crest.onboarding.completed", "-bool", "YES")
    def keep(self): 
        if self.crest: shutil.rmtree(self.dir + ".kept", ignore_errors=True); shutil.copytree(self.dir, self.dir + ".kept")
    def renew(self):
        if self.crest and os.path.exists(self.dir + ".kept"): shutil.rmtree(self.dir); shutil.copytree(self.dir + ".kept", self.dir)
    def start(self):
        c = ["open", "-n"]; watch = own = None
        if E("PROFILE"): watch = subprocess.Popen(["sample", "Crest", "10", "1", "-wait", "-mayDie", "-file", f"{W}/launch-{self.name}.txt"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); time.sleep(1)
        if self.crest: c += ["--env", "CREST_ISOLATED_SESSION=1", "--env", "CREST_ISOLATED_PERSISTENCE_ID=" + self.name, "--env", "CREST_USE_IN_MEMORY_CREDENTIALS=1", self.path, "--args", f"--user-data-dir={W}/profile-{self.name}", "--no-first-run", "--use-mock-keychain", "--crest-control-plane", "-ApplePersistenceIgnoreState", "YES"] + E("FLAGS", "").split() + self.extra
        elif self.tag == "chrome": c += [self.path, "--args", f"--user-data-dir={W}/profile-chrome", "--no-first-run", "--no-default-browser-check", "--use-mock-keychain"]
        else: c = ["open", self.path]
        if self.crest and E("BLOCK"):  # a sandbox profile that keeps the person's own library out of reach; the app starts without `open`, which would leave the sandbox
            i = c.index(self.path); env = dict(os.environ, **dict(x.split("=", 1) for x in c[2:i] if "=" in x)); b = plistlib.load(open(self.path + "/Contents/Info.plist", "rb"))["CFBundleExecutable"]
            t = time.time(); own = subprocess.Popen(["sandbox-exec", "-f", E("BLOCK"), f"{self.path}/Contents/MacOS/{b}", *c[i + 2:]], env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
        else: t = time.time(); sh(*c)
        pid, seen, w, h, x, y = (float(v) for v in (tool("window", own.pid if own else self.path if self.crest or self.tag == "chrome" else "/", 60) or "0 0 0 0 0 0").split())
        if self.tag == "safari": pid = float(sh("pgrep", "-x", "Safari").split()[0])
        if not pid and self.crest:  # the app may run without `window` recognizing it: a second copy beside it would spoil every later start
            for l in sh("ps", "-axo", "pid=,comm=").splitlines():
                if self.path in l and "/MacOS/" in l and "Helper" not in l: pid = float(l.split()[0]); say("UNSEEN", app=self.label, pid=int(pid)); break
        self.pid = int(pid); os.environ["ONLY"] = str(self.pid); self.box = (x, y, w, h); return seen - t
    def front(self): return tool("front", self.pid)
    def stop(self):
        self.front(); tool("key", 12, "cmd")
        for _ in range(16):
            if not self.pid or not sh("ps", "-p", str(self.pid), "-o", "pid="): break
            time.sleep(.5)
        else: sh("kill", "-9", str(self.pid)); say("KILLED", app=self.label)
        time.sleep(3)
    def go(self, url, tab=True):
        if tab: tool("key", 17, "cmd"); time.sleep(1.2)
        if not self.crest: tool("key", 37, "cmd"); time.sleep(.3)
        before = seen() if "/a/" in url else 0
        tool("text", url); time.sleep(.4); tool("key", 36)
        if not self.crest and "/a/" in url:
            time.sleep(2)
            if seen() == before: sh("open", "-a", self.path, "http://" + url); print("OPENED without the address field", self.label, flush=True)
        elif not self.crest:
            time.sleep(6)
            if "GET" not in open(LOG).read().rsplit("---", 1)[-1]: sh("open", "-a", self.path, "http://" + url)
def made_up(path, history):
    """Two Spaces with 14 tabs each, some pinned, and `history` visited pages in each, in the form 0.14.0 keeps; later versions take it over as they do at an update."""
    import random, uuid
    rnd = random.Random(7); new = lambda: str(uuid.UUID(int=rnd.getrandbits(128), version=4)).upper(); c = sqlite3.connect(path); core = json.loads(c.execute("select data from checkpoint where part='core'").fetchone()[0]); base = core["spaces"][0]; tab = base["tabs"][0]; core["spaces"] = []
    c.execute("delete from checkpoint where part != 'core'"); words = "river stone cloud garden window letter market bridge summer paper winter candle forest engine harbor".split()
    for n, name in enumerate(("Home", "Office")):
        sp = json.loads(json.dumps(base)); sid = new(); sp.update(id={"rawValue": sid}, name=name, folders=[]); sp["profile"]["id"] = new(); sp["tabs"] = []
        for i in range(14):
            t = json.loads(json.dumps(tab)); t.pop("folderID", None); u = f"https://{words[i]}.example/{words[(i * 3 + n) % 15]}"; t.update(id={"rawValue": new()}, title=f"{words[i].title()} {name}", url=u, placement="pinned" if i < 6 else "current", lastActivatedAt=820000000.0 + i, faviconURL=f"https://{words[i]}.example/favicon.ico")
            t["savedURL"] = u if i < 6 else None
            if i >= 6: t.pop("savedURL")
            sp["tabs"].append(t)
        core["spaces"].append(sp); now = time.time() - 978307200
        visits = [{"id": new(), "url": f"https://{rnd.choice(words)}{rnd.randrange(60)}.example/{rnd.choice(words)}/{rnd.choice(words)}-{i}", "title": " ".join(rnd.choice(words) for _ in range(6)).title(), "firstVisitedAt": now - i * 700 - 90000, "lastVisitedAt": now - i * 700 - 60, "visitCount": rnd.randrange(1, 9)} for i in range(history)]
        c.execute("insert into checkpoint(part,data) values(?,?)", ("history." + sid, json.dumps(visits).encode()))
    core["defaultSpaceID"] = core["spaces"][0]["id"]; c.execute("update checkpoint set data=? where part='core'", (json.dumps(core).encode(),)); c.commit(); c.close()
def seen(): return sum(1 for x in open(LOG) if x.startswith("seen"))
def measure(app, name, seconds):
    a = total(app.pid); t = time.time(); time.sleep(seconds); b = total(app.pid); s = time.time() - t; u = used(a, b)
    say("REST", app=app.label, state=name, cpu_ms_s=round(sum(v[0] for v in u.values()) / s, 2), wakes_s=round(sum(v[1] for v in u.values()) / s, 1), mw=round(sum(v[2] for v in u.values()) / s / 1e6, 1), written_kb_s=round(sum(v[3] for v in u.values()) / s / 1024, 2),
        by={k: [round(v[0] / s, 2), round(v[1] / s, 1)] for k, v in u.items()}, mem=round(add(b, "mem")), mem_by=group(b), processes=len(b))
def group(p):
    o = {}
    for x in p: o[short(x["name"])] = round(o.get(short(x["name"]), 0) + x["mem"])
    return o
def sample(app, name, seconds=8):
    f = f"{W}/{name}.txt"; sh("sample", str(app.pid), str(seconds), "1", "-mayDie", "-file", f)
    if os.path.exists(f): print("SAMPLE", name, flush=True); print(sh(sys.executable, "-I", f"{HERE}/tree.py", f), flush=True)
def resources(app, r):
    app.renew(); wait = app.start()
    if not app.pid: say("NOWINDOW", app=app.label); shot(f"nowindow-{app.name}"); return
    time.sleep(max(0, 10 - wait)); p = total(app.pid); say("LAUNCH", app=app.label, round=r, window_ms=round(wait * 1000), cpu_ms_10s=round(add(p, "cpu")), app_cpu=round(sum(x["cpu"] for x in p if short(x["name"]) == "app")), mem=round(add(p, "mem")), mem_by=group(p), peak_app=round(max(x["peak"] for x in p)))
    app.front(); x, y, w, h = app.box; tool("move", x + w * .6, y + h * .6); time.sleep(20)
    if r == 0: shot("start-" + app.name)
    if E("PROFILE"): print("SAMPLE launch", flush=True); print(sh(sys.executable, "-I", f"{HERE}/tree.py", f"{W}/launch-{app.name}.txt", "60"), flush=True); profile(app); return
    measure(app, "start", 30)
    n = seen(); a = total(app.pid); t = time.time()
    for i in range(10): app.go(f"127.0.0.1:8123/a/{i}?r{r}"); time.sleep(2.5)
    b = total(app.pid); u = used(a, b); say("OPEN10", app=app.label, round=r, cpu_ms_each=round(sum(v[0] for v in u.values()) / 10), by={k: round(v[0] / 10) for k, v in u.items()}, loaded=seen() - n)
    time.sleep(25)
    if r == 0: shot("tabs-" + app.name)
    measure(app, "10 tabs", 30)
    if r == 0 and app.crest: sample(app, f"rest-{app.name}")
    a = total(app.pid)
    for i in range(20): tool("ctrltab"); time.sleep(.6)
    b = total(app.pid); u = used(a, b); say("SWITCH", app=app.label, round=r, cpu_ms_each=round(sum(v[0] for v in u.values()) / 20, 1), by={k: round(v[0] / 20, 1) for k, v in u.items()})
    time.sleep(1); tool("move", x + w * .6, y + h * .6); time.sleep(.3); a = total(app.pid)
    for i in range(4): tool("wheel", 60, -30); tool("wheel", 60, 30)
    b = total(app.pid); u = used(a, b); say("SCROLL", app=app.label, round=r, cpu_ms_s=round(sum(v[0] for v in u.values()) / 7.7, 1), by={k: round(v[0] / 7.7, 1) for k, v in u.items()})
    if r == 0:
        for i in range(30): app.go(f"127.0.0.1:8123/a/{i % 10}?c{i}"); time.sleep(1.6); tool("key", 13, "cmd"); time.sleep(.6)
        time.sleep(25); p = total(app.pid); say("CHURN", app=app.label, mem=round(add(p, "mem")), mem_by=group(p), processes=len(p)); shot("churn-" + app.name)
    tool("hide", app.pid); time.sleep(15); measure(app, "hidden", 45)
    app.stop()
def profile(app):
    """Where the time goes while tabs open, switch, scroll and close."""
    def during(name, act):
        f = f"{W}/{name}-{app.name}.txt"; p = subprocess.Popen(["sample", str(app.pid), "9", "1", "-mayDie", "-file", f], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); time.sleep(.5); act(); p.wait(60)
        print("SAMPLE", name, flush=True); print(sh(sys.executable, "-I", f"{HERE}/tree.py", f, "50"), flush=True)
    during("open", lambda: [(app.go(f"127.0.0.1:8123/a/{i}?p"), time.sleep(1.4)) for i in range(3)]); during("switch", lambda: [(tool("ctrltab"), time.sleep(.6)) for i in range(12)])
    during("close", lambda: [(tool("key", 13, "cmd"), time.sleep(1.5)) for i in range(3)]); tool("hide", app.pid); time.sleep(10); during("hidden", lambda: None); app.stop()
def bench(app, r, test):
    app.renew(); open(LOG, "a").write("---\n"); app.start(); time.sleep(12); app.front()
    paths = {"speedometer": "Speedometer3.1/?startAutomatically=true", "jetstream": "JetStream2.2/", "jetstream3": "JetStream3.0/", "motionmark": "MotionMark1.3.1/"}
    p = paths.get(test, test); x, y, w, h = app.box; tool("move", x + w * .6, y + h - 3); mark = len(open(LOG).read()); a = total(app.pid); t = time.time(); app.go("127.0.0.1:8123/" + p); done = ""
    limit = int(E("LIMIT", "900")); lit = False; sampled = False
    while time.time() - t < limit and not done:
        time.sleep(3); new = open(LOG).read()[mark:]; done = next((l for l in new.splitlines() if l.startswith("RESULT")), "")
        if time.time() - t > 25 and not lit: shot(f"bench-{test}-{app.name}-{r}"); lit = True
        if time.time() - t > 14 and not sampled: sampled = True; r == 0 and E("PROFILE") and sample(app, f"during-{test}-{app.name}", 8)
    time.sleep(4); new = open(LOG).read()[mark:]; done = ([l for l in new.splitlines() if l.startswith("RESULT")] or [""])[-1]
    b = total(app.pid); u = used(a, b); say("BENCH", app=app.label, test=test, round=r, blocking=E("BLOCKING", "default"), result=done[:1800], seconds=round(time.time() - t), cpu_s={k: round(v[0] / 1000, 1) for k, v in u.items()}, mem=round(add(b, "mem")), mem_by=group(b))
    if not done or r == 0: print("LOG", new[:2500], flush=True)
    app.stop()
def busy(app, name, act):
    """Runs `act` while the app is sampled: milliseconds its main thread worked, and where."""
    f = f"{W}/{name}.txt"; p = subprocess.Popen(["sample", str(app.pid), "40", "1", "-mayDie", "-file", f], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); time.sleep(.8)
    a = total(app.pid); act(); b = total(app.pid); p.send_signal(2); p.wait(60); time.sleep(.5)
    top = sh(sys.executable, "-I", f"{HERE}/tree.py", f, "14"); m = [l for l in top.splitlines() if l.startswith("MAIN")]
    return used(a, b), (json.loads(m[0][5:]) if m else {}), top
def act(app, r, name, times, one):
    u, main, top = busy(app, f"{name}-{app.name}", lambda: [one(i) for i in range(times)])
    say("ACT", app=app.label, round=r, act=name, cpu_ms_each=round(sum(v[0] for v in u.values()) / times, 1), by={k: round(v[0] / times, 1) for k, v in u.items()}, main_ms_each=round(main.get("busy", 0) / times, 1), share=main)
    if r == 0: print("SAMPLE", name, app.label, flush=True); print(top, flush=True)
def actions(app, r):
    x, y, w, h = app.box; app.front(); tool("move", x + w * .6, y + h * .6)
    act(app, r, "tab", 20, lambda i: (tool("ctrltab"), time.sleep(.6)))
    act(app, r, "space", 10, lambda i: (tool("key", 124, "cmd,alt"), time.sleep(1.2)))
    if r == 0: shot("space-" + app.name)
    act(app, r, "spaceback", 10, lambda i: (tool("key", 123, "cmd,alt"), time.sleep(1.2)))
    act(app, r, "sidebar", 10, lambda i: (tool("key", 1, "cmd"), time.sleep(.9)))
    act(app, r, "scroll", 6, lambda i: tool("wheel", 60, -30 if i % 2 == 0 else 30))
    act(app, r, "newtab", 6, lambda i: (tool("key", 17, "cmd"), time.sleep(1), tool("key", 53), time.sleep(.6)))
def smooth(name, app, r, seconds, one, times):
    """The frames the screen drew while `one` ran, without a sample beside it."""
    p = subprocess.Popen([TOOL, "frames", str(seconds)], stdout=subprocess.PIPE, text=True); p.stdout.readline(); time.sleep(.3); [one(i) for i in range(times)]
    try: out = p.communicate(timeout=30)[0].strip()
    except subprocess.TimeoutExpired: p.kill(); out = "none"
    say("FRAMES", app=app.label, round=r, act=name, times=times, drew=json.loads(out) if out.startswith("{") else out[:200])
def address(app, r):
    """Command-T, an address typed letter by letter, and one pasted, with four tabs loaded."""
    app.renew()
    if E("PIN"): pin(app)
    wait = app.start()
    if not app.pid: say("NOWINDOW", app=app.label); shot(f"nowindow-{app.name}"); return
    time.sleep(max(0, 20 - wait)); app.front(); x, y, w, h = app.box; tool("move", x + w * .6, y + h * .8)
    for i in range(4): app.go(f"127.0.0.1:8123/a/{i}?d{r}"); time.sleep(1.5)
    time.sleep(8); say("PAGES", app=app.label, round=r, processes=sum(short(p["name"]) == "page" for p in total(app.pid))); shot(f"before-{r}-" + app.name); word1 = "river1.ex"; sh("pbcopy", input="https://stone.example/paper/forest")
    typed = ["T", *word1, "E", "E", "-"]; pasted = ["T", "-", "V", "-", "E", "E", "-"]
    for pace in (150, 400):
        say("ANSWERS", app=app.label, round=r, pace=pace, first_and_last_ms=json.loads(tool("answers", pace, *typed) or "null")); time.sleep(1); tool("key", 53); time.sleep(1.5)
    for i in range(3): say("PASTE", app=app.label, round=r, first_and_last_ms=json.loads(tool("answers", 700, *pasted) or "null")); time.sleep(1); tool("key", 53); time.sleep(1.5)
    sh("pbcopy", input="127.0.0.1:8123/a/7")
    for i in range(3): say("RETURN", app=app.label, round=r, first_and_last_ms=json.loads(tool("answers", 1200, "T", "V", "R", "-") or "null")); time.sleep(1)
    act(app, r, "command-t", 5, lambda i: (tool("key", 17, "cmd"), time.sleep(1.2), tool("key", 53), time.sleep(.8)))
    tool("key", 17, "cmd"); time.sleep(1.2); act(app, r, "letters", 9, lambda i: (tool("text", word1[i]), time.sleep(.3))); shot(f"typed-{r}-" + app.name); tool("key", 53); time.sleep(.5); tool("key", 53); time.sleep(1)
    act(app, r, "paste", 4, lambda i: (tool("key", 17, "cmd"), time.sleep(1), tool("key", 9, "cmd"), time.sleep(.7), tool("key", 53), time.sleep(.4), tool("key", 53), time.sleep(.6)))
    act(app, r, "open", 5, lambda i: (tool("key", 17, "cmd"), time.sleep(1), tool("key", 9, "cmd"), time.sleep(.7), tool("key", 36), time.sleep(2))); shot(f"opened-{r}-" + app.name)
    app.stop()
def pin(app):
    """Pins every test extension in every profile, as the person's own pins are kept."""
    made = [x.split("=", 1)[1].split(",") for x in app.extra if x.startswith("--load-extension=")]
    ids = ["".join(chr(97 + int(c, 16)) for c in hashlib.sha256(os.path.realpath(d).encode()).hexdigest()[:32]) for d in (made[0] if made else [])]; done = 0
    for folder, _, files in os.walk(f"{W}/profile-{app.name}"):
        if "Preferences" in files:
            f = folder + "/Preferences"
            try: j = json.load(open(f))
            except ValueError: continue
            j.setdefault("extensions", {})["pinned_extensions"] = ids; json.dump(j, open(f, "w")); done += 1
    print("PINNED", app.label, done, ids[:2], flush=True)
def check(app, r):
    """Every way the address list closes, and the pinned row, a picture after each."""
    app.renew(); pin(app); wait = app.start()
    if not app.pid: say("NOWINDOW", app=app.label); shot(f"nowindow-{app.name}"); return
    n = [0]
    def see(what): n[0] += 1; print("STEP", n[0], what, app.label, flush=True); shot(f"check-{r}-{n[0]:02d}-{what}-" + app.name)
    time.sleep(max(0, 20 - wait)); app.front(); x, y, w, h = app.box; tool("move", x + w * .6, y + h * .8)
    for i in range(2): app.go(f"127.0.0.1:8123/a/{i}?d{r}"); time.sleep(2)
    time.sleep(6); see("pins")
    tool("key", 17, "cmd"); time.sleep(1.5); see("list"); tool("key", 53); time.sleep(.6); tool("key", 53); time.sleep(1); see("escape"); tool("key", 49); time.sleep(1); see("space-scrolls-page")
    tool("key", 17, "cmd"); time.sleep(1.2); tool("click", x + w * .9, y + h * .9); time.sleep(1.2); see("clicked-outside")
    sh("pbcopy", input="127.0.0.1:8123/a/5"); tool("key", 17, "cmd"); time.sleep(1); tool("key", 9, "cmd"); time.sleep(.8); tool("key", 36); time.sleep(2.5); see("return-new-tab"); tool("key", 49); time.sleep(1); see("space-scrolls-new-page")
    sh("pbcopy", input="127.0.0.1:8123/a/6"); tool("key", 37, "cmd"); time.sleep(1); tool("key", 9, "cmd"); time.sleep(.8); tool("key", 36); time.sleep(2.5); see("return-same-tab")
    tool("key", 17, "cmd"); time.sleep(1); tool("text", "Article 1"); time.sleep(1.2); tool("key", 125); time.sleep(.5); see("open-tab-listed"); tool("key", 36); time.sleep(2); see("switched-to-tab")
    tool("key", 124, "cmd,alt"); time.sleep(2); see("other-space"); tool("key", 123, "cmd,alt"); time.sleep(2); see("back")
    if E("PINAT"):  # the first pinned tile's place in the window
        px, py = (float(v) for v in E("PINAT").split(",")); tool("rightclick", x + w * px, y + h * py); time.sleep(1.5); see("pin-menu"); tool("text", "Unpin"); time.sleep(.5); tool("key", 36); time.sleep(2); see("unpinned")
    app.stop()
def parts(app, r):
    """What Crest's own memory is made of: on the Start Page, after some use, and with two pages."""
    app.renew(); wait = app.start()
    if not app.pid: say("NOWINDOW", app=app.label); shot(f"nowindow-{app.name}"); return
    def show(state):
        say("REST", app=app.label, state=state, cpu_ms_s=0, mem=round(sum(p["mem"] for p in total(app.pid) if short(p["name"]) == "app")))
        print("PARTS", app.label, r, state, flush=True); out = sh("footprint", str(app.pid), timeout=60); print("\n".join(l for l in out.splitlines() if "MB" in l or "phys_footprint" in l), flush=True)
        out = sh("vmmap", "-summary", str(app.pid), timeout=120); k = out.find("MALLOC ZONE"); print(out[k:k + 2500] if k > 0 else out[-1500:], flush=True)
    time.sleep(max(0, 25 - wait)); app.front(); x, y, w, h = app.box; shot(f"parts-{r}-" + app.name); show("start")
    for i in range(6): tool("key", 17, "cmd"); time.sleep(.8); tool("text", "river stone"); time.sleep(.6); tool("key", 53); time.sleep(.3); tool("key", 53); time.sleep(.6)
    for i in range(6): tool("key", 1, "cmd"); time.sleep(.9)
    time.sleep(20); show("used")
    for i in range(2): app.go(f"127.0.0.1:8123/a/{i}?p{r}"); time.sleep(3)
    time.sleep(20); show("two pages"); app.stop()
def still(app, r):
    """Crest with no page open: only the Start Page. Every step a person feels, its cost on the main thread and the frames drawn."""
    app.renew(); wait = app.start()
    if not app.pid: say("NOWINDOW", app=app.label); shot(f"nowindow-{app.name}"); return
    time.sleep(max(0, 20 - wait)); app.front(); x, y, w, h = app.box; tool("move", x + w * .6, y + h * .6); time.sleep(10); shot(f"still-{r}-" + app.name); measure(app, "start page", 30)
    row = x + 110; letters = "river stone cloud"
    def palette(i): tool("key", 17, "cmd"); time.sleep(1)
    def leave(i): tool("key", 53); time.sleep(.8)
    def word(i): tool("text", letters)
    def menu(i): tool("click", x + 0 + [62, 110, 150, 195][i % 4], 12); time.sleep(.7); tool("key", 53); time.sleep(.4)
    acts = [("palette", lambda i: (palette(i), leave(i)), 5, 10.5), ("space", lambda i: (tool("key", 124 if i < 4 else 123, "cmd,alt"), time.sleep(1)), 8, 9.5), ("sidebar", lambda i: (tool("key", 1, "cmd"), time.sleep(.9)), 8, 9), ("hover", lambda i: tool("sweep", row, y + 150, row, y + h - 60, 60) if i % 2 == 0 else tool("sweep", row, y + h - 60, row, y + 150, 60), 4, 5.5),
            ("sidebarscroll", lambda i: tool("wheel", 60, -30 if i % 2 == 0 else 30), 4, 5.5)]
    for name, one, times, seconds in acts:
        if name == "sidebarscroll": tool("move", row, y + h * .5); time.sleep(.5)
        smooth(name, app, r, seconds, one, times); time.sleep(1.5); act(app, r, name, times, one); time.sleep(1)
        if r == 0: shot(f"{name}-" + app.name)
    tool("move", x + w * .6, y + h * .6); palette(0); smooth("typing", app, r, 4, word, 1); shot(f"typed-{r}-" + app.name); leave(0); leave(0); palette(0)
    act(app, r, "typing", 1, word); leave(0); leave(0); act(app, r, "menu", 8, menu); leave(0); measure(app, "start page later", 20)
    for i in range(2): app.go(f"127.0.0.1:8123/a/{i}?s{r}"); time.sleep(2)
    tool("move", x + w * .6, y + h * .6); tool("click", x + w * .6, y + h * .6); time.sleep(1)
    act(app, r, "typing in a page", 1, word); act(app, r, "clicks in a page", 10, lambda i: (tool("click", x + w * .6, y + h * .6), time.sleep(.3))); act(app, r, "tab", 12, lambda i: (tool("ctrltab"), time.sleep(.6))); smooth("page scroll", app, r, 5, lambda i: tool("wheel", 60, -30 if i % 2 == 0 else 30), 4); measure(app, "two tabs", 20); app.stop()
def session(app, r):
    """An ordinary day: start, open tabs, move about, quit, start again. What does the second start bring back?"""
    n = int(E("TABS", "20")); app.renew(); wait = app.start()
    if not app.pid: say("NOWINDOW", app=app.label); shot(f"nowindow-{app.name}"); return
    time.sleep(max(0, 10 - wait)); app.front(); time.sleep(15); measure(app, "start", 20); k = seen(); a = total(app.pid)
    for i in range(n): app.go(f"127.0.0.1:8123/a/{i}?r{r}"); time.sleep(1.2)
    time.sleep(20); b = total(app.pid); u = used(a, b); say("OPENED", app=app.label, round=r, tabs=n, loaded=seen() - k, cpu_ms_each=round(sum(v[0] for v in u.values()) / n), by={q: round(v[0] / n) for q, v in u.items()}); measure(app, f"{n} tabs", 20)
    if r == 0: shot("tabs-" + app.name)
    if E("ACTIONS", "1") == "1": actions(app, r); time.sleep(10); measure(app, "after actions", 20)
    if E("LONG"):
        for turn in range(int(E("LONG"))):
            for i in range(20): app.go(f"127.0.0.1:8123/a/{i}?c{turn}.{i}"); time.sleep(1.2); tool("key", 13, "cmd"); time.sleep(.5)
            time.sleep(20); measure(app, f"after {20 * (turn + 1)} opened and closed", 15)
    app.stop()
    for again in range(int(E("RESTARTS", "1"))):
        k = seen(); wait = app.start(); time.sleep(max(0, 10 - wait)); p = total(app.pid); say("RESTART", app=app.label, round=r, window_ms=round(wait * 1000), cpu_ms_10s=round(add(p, "cpu")), app_cpu=round(sum(x["cpu"] for x in p if short(x["name"]) == "app")), mem=round(add(p, "mem")), mem_by=group(p), loaded=seen() - k, processes=len(p))
        app.front(); time.sleep(50); p = total(app.pid); say("SETTLED", app=app.label, round=r, cpu_ms_60s=round(add(p, "cpu")), mem=round(add(p, "mem")), mem_by=group(p), loaded=seen() - k, processes=len(p), peak_app=round(max(x["peak"] for x in p)))
        if r == 0: shot("again-" + app.name)
        measure(app, "restarted", 20); tool("hide", app.pid); time.sleep(10); measure(app, "restarted, hidden", 30); app.stop()
def starts(app, r):
    """How soon the window comes back, start after start, with a few tabs open."""
    app.renew(); wait = app.start()
    if not app.pid: say("NOWINDOW", app=app.label); shot(f"nowindow-{app.name}"); return
    time.sleep(max(0, 15 - wait)); app.front()
    for i in range(5): app.go(f"127.0.0.1:8123/a/{i}?r{r}"); time.sleep(1.2)
    time.sleep(5); app.stop(); ms, asked, shown = [], [], []
    for i in range(int(E("STARTS", "5"))):
        size = os.path.getsize(LOG); begun = time.time(); wait = app.start(); ms.append(round(wait * 1000)); time.sleep(10)
        if wait < 0:  # no window within a minute: what is there instead?
            pids = [l.split(None, 1) for l in sh("ps", "-axo", "pid=,comm=").splitlines() if app.path in l and "Helper" not in l and "MacOS/" in l]
            say("LOST", app=app.label, round=r, start=i, running=pids); print(tool("list", app.path), flush=True); shot(f"lost-{r}-{i}-" + app.name)
            for q in pids: print(sh("sample", q[0], "2", "-mayDie", timeout=40)[:6000], flush=True)
            if pids: app.pid = int(pids[0][0]); os.environ["ONLY"] = str(app.pid); print(tool("front", app.pid), flush=True); time.sleep(3); shot(f"lost-front-{r}-{i}-" + app.name); print(tool("list", app.path), flush=True)
        with open(LOG) as f: f.seek(size); lines = [l.split() for l in f]
        for k, into in (("asked", asked), ("shown", shown)): into.append(next((round((float(l[1]) - begun) * 1000) for l in lines if l[0] == k), None)); app.front(); time.sleep(1)
        if i == 0 and r == 0: shot("starts-" + app.name)
        app.stop()
    say("STARTS", app=app.label, round=r, window_ms=ms, asked_ms=asked, shown_ms=shown)
def flag(app):
    """What the device store says of the last start: 1 or more when it ended while its pages reopened."""
    f = app.dir + ("/session.sqlite" if app.tag == "v0.14.0" else "/Library/device.sqlite")
    try: c = sqlite3.connect(f"file:{f}?mode=ro", uri=True, timeout=5); v = c.execute("select reopening_pages from device_launch").fetchone(); c.close(); return v[0] if v else 0
    except Exception as x: return repr(x)
def running(app): return [l.strip()[:110] for l in sh("ps", "-axo", "pid=,ppid=,etime=,comm=").splitlines() if app.path in l and "/MacOS/" in l and "Helper" not in l]
def crashes(): return sorted(x for d in (os.path.expanduser("~/Library/Logs/DiagnosticReports"), "/Library/Logs/DiagnosticReports") if os.path.isdir(d) for x in os.listdir(d) if "rest" in x)
def quits(app, r):
    """Start, a few seconds, quit, again and again: is each normal quit written down as one?"""
    import random
    rnd = random.Random(f"{app.tag}{r}"); app.renew(); app.start(); time.sleep(10); app.front(); app.go(f"127.0.0.1:8123/a/{r}?q"); time.sleep(4); rows = []; how = E("QUIT", "key")
    for i in range(int(E("QUITS", "20"))):
        during = flag(app); known = crashes(); pid = app.pid; before = running(app); t = time.time()
        if how == "key": app.front(); tool("key", 12, "cmd")
        else: tool("quit", pid)
        marks = []
        while sh("ps", "-p", str(pid), "-o", "pid=") and time.time() - t < 20: marks.append(flag(app)); time.sleep(.1)
        left = round(time.time() - t, 1); after = flag(app); time.sleep(2); later = flag(app); new = [x for x in crashes() if x not in known]; rows.append([during, later])
        if later or new or left >= 20 or running(app):
            say("ODDQUIT", app=app.label, round=r, turn=i, how=how, during=during, marks=marks, after=after, later=later, seconds=left, before=before, running=running(app), crashes=new); shot(f"odd-{r}-{i}-" + app.name)
            for l in sh("log", "show", "--last", "40s", "--info", "--style", "compact", "--predicate", f"processID == {pid} AND (subsystem CONTAINS[c] 'crest' OR messageType >= 16)", timeout=80).splitlines()[-40:]: print("LOG", l[:300], flush=True)
            for x in new[:1]:
                for d in (os.path.expanduser("~/Library/Logs/DiagnosticReports/"), "/Library/Logs/DiagnosticReports/"):
                    if os.path.exists(d + x): print("CRASH", open(d + x, errors="replace").read()[:9000].replace("\n", "\nCRASH "), flush=True)
            for q in running(app): sh("kill", "-9", q.split()[0])
        begun = os.path.getsize(LOG); app.start()
        if not app.pid or later:
            q = running(app); print(tool("list", app.path), flush=True); shot(f"after-odd-{r}-{i}-" + app.name)
            if q: app.pid = int(q[0].split()[0]); os.environ["ONLY"] = str(app.pid); app.front(); time.sleep(1); tool("key", 36); time.sleep(6); shot(f"answered-{r}-{i}-" + app.name); print(tool("list", app.path), flush=True); say("ANSWERED", app=app.label, flag=flag(app), windows=tool("window", app.pid, 5))
        time.sleep(rnd.uniform(1, float(E("HOLD", "9"))))
    say("QUITS", app=app.label, round=r, how=how, during_after=rows); app.stop()
def main():
    if not E("CI") and "/" in E("APPS", "") and not E("BLOCK"): sys.exit("Set BLOCK to the sandbox profile that keeps the person's library out of reach")
    mode = sys.argv[1]; subprocess.run(["swiftc", "-O", "-o", TOOL, HERE + "/tool.swift"], check=True); open(LOG, "w").close(); site = subprocess.Popen([sys.executable, HERE + "/site.py", LOG], stderr=subprocess.DEVNULL)
    say("MACHINE", os=sh("sw_vers", "-productVersion"), cpu=sh("sysctl", "-n", "machdep.cpu.brand_string"), cores=sh("sysctl", "-n", "hw.ncpu"), mem=sh("sysctl", "-n", "hw.memsize"), chrome=sh("defaults", "read", "/Applications/Google Chrome.app/Contents/Info", "CFBundleShortVersionString"), safari=sh("defaults", "read", "/Applications/Safari.app/Contents/Info", "CFBundleShortVersionString"))
    apps = [App(t, e, l) for l in E("LIBS", "s426").split() for e in E("ENGINES", "chromium webkit").split() for t in E("APPS", "v0.14.0").split() if t not in ("safari", "chrome")] + [App(t, "", "") for t in E("APPS", "").split() if t in ("safari", "chrome")]
    for a in apps:
        if a.tag == "safari" and not E("CI"): sys.exit("Safari would use the person's own profile; measure it on a cloud Mac")
        a.install(); a.prepare(); wait = a.start(); time.sleep(float(E("WARM", "60"))); p = total(a.pid) if a.pid else []
        say("FIRST", app=a.label, window_ms=round(wait * 1000), cpu_ms=round(add(p, "cpu")), peak_app=round(max([x["peak"] for x in p] or [0])), mem_by=group(p), version=sh("defaults", "read", a.path + "/Contents/Info", "CFBundleShortVersionString")); shot("first-" + a.name)
        if a.pid and a.crest: a.front(); tool("key", 13, "cmd"); time.sleep(2)
        if a.pid: a.stop()
        a.keep()
    begun = time.time()
    for r in range(int(E("ROUNDS", "2"))):
        for a in (apps if r % 2 == 0 else apps[::-1]):
            for t in (E("TESTS", "speedometer").split() if mode == "bench" else [""]):
                if time.time() - begun > float(E("BUDGET", "9000")): print("ERROR out of time", a.label); continue
                try: bench(a, r, t) if t else {"session": session, "still": still, "address": address, "parts": parts, "check": check, "starts": starts, "quits": quits}.get(mode, resources)(a, r)
                except Exception as x: say("ERROR", app=a.label, error=repr(x)); a.pid and sh("kill", "-9", str(a.pid))
    site.kill(); print("DONE")
main()
