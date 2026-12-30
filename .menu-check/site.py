import http.server, sys, threading, time
LEAVE = b"""<!doctype html><meta name=viewport content="width=device-width"><title>leave</title><style>body{margin:0;font:20px system-ui}textarea{font:20px system-ui;position:absolute;left:5vw;top:5vh;width:90vw;height:45vh;box-sizing:border-box}a{position:absolute;left:5vw;width:90vw;height:9vh;background:#cde}</style>
<textarea></textarea><a style="top:55vh" href="/green">same site</a><a style="top:66vh" href="http://localhost:8811/green">other site</a><a style="top:77vh" href="/hop">hop site</a><a style="top:88vh" href="http://localhost:8811/file">file site</a>
<script>let k;document.querySelector('textarea').oninput=e=>{clearTimeout(k);k=setTimeout(()=>e.target.blur(),700)};if(location.search=='?busy')setInterval(()=>{let n=Date.now();while(Date.now()-n<400);},450);addEventListener('beforeunload',e=>{let t=document.querySelector('textarea').value;navigator.sendBeacon('/fired?'+encodeURIComponent(t));if(t){e.preventDefault();e.returnValue='x'}})</script>"""
LINKS = b"""<!doctype html><meta name=viewport content="width=device-width"><title>links</title><style>body{margin:0;font:24px system-ui}a,button{position:absolute;left:5vw;width:90vw;height:20vh;background:#cde;border:0;font:24px system-ui;display:block}</style>
<a style="top:5vh" href="/green">green link</a><a style="top:30vh" href="/blue">blue link</a><button style="top:55vh" onclick="open('/popup','p','width=500,height=400')">open popup</button>"""
POPUP = b"""<!doctype html><title>popup</title><body style="margin:0;background:#fc6"><button style="width:100vw;height:100vh;font:30px system-ui;background:none;border:0" onclick="window.close()">close me</button>"""
PAGES = {"/leave": LEAVE, "/links": LINKS, "/popup": POPUP, "/blue": b"<!doctype html><title>blue</title><body style='background:#1565c0;color:#fff'>blue page <a href='/green' style='position:absolute;top:30vh;left:5vw;width:90vw;height:30vh;background:#cde'>green link</a>"}
class H(http.server.BaseHTTPRequestHandler):
    def reply(self):
        if self.path == "/hop":
            self.send_response(302); self.send_header("Location", "http://localhost:8811/green"); self.send_header("Content-Length", "0"); self.end_headers(); return
        if self.path == "/file":
            self.send_response(200); self.send_header("Content-Type", "application/octet-stream"); self.send_header("Content-Disposition", "attachment; filename=made-up.bin"); self.send_header("Content-Length", "4"); self.end_headers(); self.wfile.write(b"abcd"); return
        self.send_response(200); self.send_header("Content-Type", "text/html"); self.end_headers()
        self.wfile.write(PAGES.get(self.path.split("?")[0]) or b"<!doctype html><title>green</title><body style='background:#2e7d32'>green page")
    def do_GET(self): print("SITE", self.server.server_port, "GET", self.path, flush=True); self.reply()
    def do_POST(self): print("SITE", self.server.server_port, "POST", self.path, flush=True); self.rfile.read(int(self.headers.get("Content-Length") or 0)); self.reply()
    def log_message(self, *a): pass
class S(http.server.ThreadingHTTPServer):
    def server_bind(self): __import__('socketserver').TCPServer.server_bind(self); self.server_name, self.server_port = self.server_address
for p in (8810, 8811): threading.Thread(target=S(("127.0.0.1", p), H).serve_forever, daemon=True).start()
import pathlib, os
os.makedirs("/tmp/menu", exist_ok=True); f = pathlib.Path("/tmp/menu/site"); f.write_text(""); last = ""
while True:
    time.sleep(0.2); now = f.read_text()
    if now and now != last: print("SITE --", now.strip(), flush=True); last = now
