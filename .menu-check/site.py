"""A made-up site on port 8124 that /tmp/menu/site turns on and off. Prints what it was asked for."""
import http.server, os, socketserver, sys, threading, time
form = "<form method=post action=/posted><input name=words value='made up words' size=16><br><button style='font:inherit;position:fixed;inset:45% 0 0 0;width:100%'>Send it</button></form>"
LEAVE = b"""<!doctype html><title>leave</title><style>body{margin:0;font:20px system-ui}textarea{font:20px system-ui;position:absolute;left:5vw;top:5vh;width:90vw;height:45vh;box-sizing:border-box}</style>
<textarea></textarea><script>let k;document.querySelector('textarea').oninput=e=>{clearTimeout(k);k=setTimeout(()=>e.target.blur(),700)};addEventListener('beforeunload',e=>{if(document.querySelector('textarea').value){e.preventDefault();e.returnValue='x'}})</script>"""
def say(*a): print("SITE", *a, flush=True)
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self): self.answer("GET")
    def do_POST(self): self.answer("POST")
    def answer(self, method):
        name = self.path.strip("/")
        if "." in name or "icon" in name: self.send_response(404); self.end_headers(); return
        sent = self.rfile.read(int(self.headers.get("Content-Length") or 0)).decode(); say(method, name, sent)
        if name == "slow": time.sleep(25)
        timed = "<script>setTimeout(()=>location.reload(),11000)</script>" if name == "timed" else ""
        body = f"<!doctype html><title>{name}</title><body style='font:600 44px system-ui;padding:60px'>{name}{form if name == 'form' else form.replace('/posted','/timed') if name == 'formtimed' else ''}{timed}".encode()
        if name == "leave": body = LEAVE
        try:
            self.send_response(200); self.send_header("Content-Type", "text/html"); self.send_header("Cache-Control", "no-store"); self.send_header("Content-Length", str(len(body))); self.end_headers(); self.wfile.write(body)
        except OSError: pass
    def log_message(self, *a): pass
class S(socketserver.ThreadingMixIn, socketserver.TCPServer): daemon_threads = True; allow_reuse_address = True
server, seen = None, None
os.makedirs("/tmp/menu", exist_ok=True)
while True:
    try: want = open("/tmp/menu/site").read().strip()
    except OSError: want = ""
    if want and want != seen:
        seen = want; word, _, rest = want.partition(" ")
        if word == "up" and not server:
            server = S(("127.0.0.1", 8124), H); threading.Thread(target=server.serve_forever, kwargs={"poll_interval": .05}, daemon=True).start()
        if word == "down" and server: server.shutdown(); server.server_close(); server = None
        say("--", want)
    time.sleep(.1)
