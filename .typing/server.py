import http.server, socketserver, sys
PAGE = b"""<!doctype html><meta charset=utf-8><title>typing</title><body style="margin:0"><textarea id=t autofocus style="width:100%;height:95vh;font:30px system-ui"></textarea><script>
let lat = [], gaps = [], last = 0, timer; const t = document.getElementById('t');
t.addEventListener('keydown', e => { const n = performance.now(); lat.push(n - e.timeStamp); if (last) gaps.push(n - last); last = n;
  clearTimeout(timer); timer = setTimeout(() => { const s = [...lat].sort((a, b) => a - b), g = [...gaps].sort((a, b) => a - b), q = (l, p) => l[Math.min(l.length - 1, Math.floor(l.length * p))].toFixed(1);
    fetch('/r', { method: 'POST', body: `keys ${s.length} text ${t.value.length} | key to page ms: median ${q(s, .5)} p90 ${q(s, .9)} max ${q(s, 1)} | gap median ${q(g, .5)} max ${q(g, 1)}` }); lat = []; gaps = []; last = 0; t.value = ''; }, 1500); });
</script>"""
class H(http.server.BaseHTTPRequestHandler):
    agent = "no page yet"
    def do_GET(self):
        if self.path == "/agent":
            b = (H.agent + "\n").encode(); self.send_response(200); self.send_header("Content-Length", str(len(b))); self.end_headers(); self.wfile.write(b); return
        if self.path == "/": a = self.headers.get("User-Agent", ""); H.agent = ("Chromium, " if "Chrome/" in a else "WebKit, ") + a
        self.send_response(200); self.send_header("Content-Type", "text/html"); self.send_header("Content-Length", str(len(PAGE))); self.end_headers(); self.wfile.write(PAGE)
    def do_POST(self):
        b = self.rfile.read(int(self.headers["Content-Length"])).decode(); open(sys.argv[1], "a").write(b + "\n")
        self.send_response(200); self.send_header("Content-Length", "0"); self.end_headers()
    def log_message(self, *a): pass
class S(socketserver.ThreadingMixIn, socketserver.TCPServer): daemon_threads = True; allow_reuse_address = True
S(("127.0.0.1", 8123), H).serve_forever()
