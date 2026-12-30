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
uid = r"[0-9A-Fa-f]{8}(-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}"
print("READY", flush=True); open("agent-ready", "w").close()
while not __import__("os").path.exists("agent-go"): time.sleep(0.5)
opened = tool("open_tab", space=space, url="http://127.0.0.1:8810/src", show=False); print("opened", opened[:200], flush=True)
tab = re.search(uid, opened).group(); time.sleep(5); open("agent-opened", "w").close(); time.sleep(4)
m = re.search(r'"open green"[^\n]*?\[uid=([^\]]+)\]', tool("take_snapshot", tab=tab))
print("click", tool("click", tab=tab, uid=m.group(1))[:200] if m else "NO BUTTON"); time.sleep(5)
print("tabs", tool("list_tabs", space=space)[:900], flush=True); open("agent-clicked", "w").close(); time.sleep(3)
p.stdin.close()
