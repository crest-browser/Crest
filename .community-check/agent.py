# Talks to a test copy of Crest the way a coding agent does. agent.py <helper> <picture folder>
import base64, json, re, subprocess, sys, threading, time
p = subprocess.Popen([sys.argv[1], "mcp"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)
threading.Timer(240, p.kill).start()
n = 0
def ask(method, params):
    global n; n += 1
    p.stdin.write(json.dumps({"jsonrpc": "2.0", "id": n, "method": method, "params": params}) + "\n"); p.stdin.flush()
    while line := p.stdout.readline():
        m = json.loads(line)
        if m.get("id") == n and "method" not in m: return m.get("result") or m
    sys.exit("the helper closed")
def tool(name, **a):
    r = ask("tools/call", {"name": name, "arguments": a}); parts = r.get("content", [])
    for c in parts:
        if c.get("type") == "image": return c["data"]
    return "".join(c.get("text", "") for c in parts) or json.dumps(r)
print("hello", json.dumps(ask("initialize", {"protocolVersion": "2025-06-18", "capabilities": {}, "clientInfo": {"name": "checker", "version": "1"}}))[:200])
p.stdin.write(json.dumps({"jsonrpc": "2.0", "method": "notifications/initialized"}) + "\n"); p.stdin.flush()
spaces = tool("list_spaces"); print("spaces", spaces[:300])
space = re.search(r"[0-9A-Fa-f]{8}(-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}", spaces).group()
opened = tool("open_tab", space=space, url="http://127.0.0.1:8810/wrap", show=True); print("opened", opened[:200])
tab = re.search(r"[0-9A-Fa-f]{8}(-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}", opened).group(); time.sleep(5)
outline = tool("take_snapshot", tab=tab); print("OUTLINE\n" + outline + "\nEND")
print("SAY holds unseen:", "UNSEEN" in outline, "| holds the password:", "hunter2" in outline)
def shot(name):
    d = tool("screenshot", tab=tab)
    try: open(f"{sys.argv[2]}/{name}.png", "wb").write(base64.b64decode(d))
    except Exception as e: print("no picture", name, str(d)[:200])
shot("0-page")
for i, name in enumerate(["Wrapped button", "Card", "Words", "Far card"], 1):
    m = re.search(r'"' + name + r'" \[uid=([^\]]+)\]', tool("take_snapshot", tab=tab))
    if not m: print("SAY", name, "| not in the outline"); continue
    answer = tool("click", tab=tab, uid=m.group(1)); time.sleep(2)
    after = tool("take_snapshot", tab=tab); print("SAY", name, "| page says", re.search(r"(clicked: [^\"\n]*|nothing clicked)", after), "|", answer[:120].replace("\n", " ")); shot(f"{i}-{name.replace(' ', '-')}")
p.stdin.close()
