"""A made-up agent: keeps one crest-browser helper running and calls a tool for each line it reads from a pipe."""
import json, subprocess, sys, threading, queue
helper, pipe, *extra = sys.argv[1:]
p = subprocess.Popen([helper, "mcp", *extra], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)
lines = queue.Queue()
threading.Thread(target=lambda: [lines.put(l) for l in p.stdout] + [lines.put(None)], daemon=True).start()
def say(m): p.stdin.write(json.dumps(m) + "\n"); p.stdin.flush()
say({"jsonrpc": "2.0", "id": 0, "method": "initialize", "params": {"protocolVersion": "2025-06-18", "capabilities": {}, "clientInfo": {"name": "Made-up agent", "version": "1"}}})
print("helper", p.pid, lines.get(timeout=20).strip()[:160], flush=True)
say({"jsonrpc": "2.0", "method": "notifications/initialized"})
n = 0
while True:
    for word in open(pipe):
        tool, label = word.strip().split(" ", 1); n += 1
        say({"jsonrpc": "2.0", "id": n, "method": "tools/call", "params": {"name": tool, "arguments": {}}})
        try:
            while True:
                m = lines.get(timeout=60)
                if m is None: print(f"ANSWER {label}: the helper ended", flush=True); sys.exit()
                m = json.loads(m)
                if m.get("id") == n:
                    r = m["result"]; print(f"ANSWER {label}: helper {p.pid} {'ERROR' if r['isError'] else 'OK'} {r['content'][0]['text'][:200]!r}", flush=True); break
                print("NOTICE", m.get("method"), flush=True)
        except queue.Empty: print(f"ANSWER {label}: nothing in a minute", flush=True)
