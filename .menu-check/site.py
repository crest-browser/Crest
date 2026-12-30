import http.server, sys, threading, time
LEAVE = b"""<!doctype html><title>leave</title><style>body{margin:0;font:20px system-ui}#w{position:absolute;left:20px;top:20px;width:400px;height:40px}a{position:absolute;left:20px;width:400px;height:40px;background:#cde}</style>
<input id=w><a style="top:80px" href="/green">same site</a><a style="top:140px" href="http://localhost:8811/green">other site</a>
<script>addEventListener('beforeunload',e=>{navigator.sendBeacon('/fired');try{webkit.messageHandlers.probe.postMessage('fired')}catch(_){}e.preventDefault();e.returnValue='x'})</script>"""
class H(http.server.BaseHTTPRequestHandler):
    def reply(self):
        self.send_response(200); self.send_header("Content-Type", "text/html"); self.end_headers()
        self.wfile.write(LEAVE if self.path.startswith("/leave") else b"<!doctype html><title>green</title><body style='background:#2e7d32'>green page")
    def do_GET(self): print("SITE", self.server.server_port, "GET", self.path, flush=True); self.reply()
    def do_POST(self): print("SITE", self.server.server_port, "POST", self.path, flush=True); self.rfile.read(int(self.headers.get("Content-Length") or 0)); self.reply()
    def log_message(self, *a): pass
for p in (8810, 8811): threading.Thread(target=http.server.ThreadingHTTPServer(("127.0.0.1", p), H).serve_forever, daemon=True).start()
while True: time.sleep(60)
