import http.server, threading, time, urllib.parse, socketserver
LINKS = b"""<!doctype html><meta name=viewport content="width=device-width"><title>links</title><style>body{margin:0;font:20px system-ui}a,p,input{position:absolute;left:5vw;width:90vw;height:12vh;box-sizing:border-box;margin:0}a{background:#cde}p{font:9vh system-ui;background:#eee}</style>
<a style="top:5vh" href="http://localhost:8811/green">linked page</a><p style="top:25vh">pineapple</p><input style="top:45vh" value="words"><a style="top:65vh" href="mailto:someone@made-up.example">mail link</a>"""
PAGE = """<!doctype html><meta name=viewport content="width=device-width"><title>questions</title><style>body{margin:0;font:18px system-ui}button,a,input{display:block;width:80vw;height:6.4vh;margin:1vh 5vw;font:18px system-ui;box-sizing:border-box}a{background:#cde}p{margin:1vh 5vw}</style>
<p id=out>no answer yet</p>
<button onclick="said('alert',alert('The page has a message.'))">Show alert</button>
<button onclick="said('confirm',confirm('Go ahead?'))">Show confirm</button>
<button onclick="said('prompt',prompt('Your colour?','green'))">Show prompt</button>
<a href="mailto:someone@made-up.example">Mail link</a>
<a href="/secret">Sign-in link</a>
<a href="/holiday.jpg">Risky file</a>
<a href="/slow">Slow file</a>
<input value="words" aria-label="Words field" oninput="onbeforeunload=e=>e.preventDefault()">
<a href="/green">Other page</a>
<script>function said(w,a){const t=w+' = '+JSON.stringify(a);out.textContent=t;fetch('/said?'+encodeURIComponent(t))}</script>"""
TIMED = """<!doctype html><meta name=viewport content="width=device-width"><title>%(n)s</title><body style="font:30px system-ui;background:%(c)s"><p id=out>page %(n)s waits</p><script>
const q=new URLSearchParams(location.search);function said(t){out.textContent=t;fetch('/said?'+encodeURIComponent(t))}
const at=+q.get('at');const go=()=>{if(q.get('mail')){location='mailto:%(n)s@made-up.example';if(!q.get('stay'))setTimeout(()=>location='http://localhost:8810/green?left-%(n)s',6000)}else said('page %(n)s confirm = '+confirm('Question of page %(n)s'))};
const tick=setInterval(()=>{if(Date.now()/1000%%60>=at&&Date.now()/1000%%60<at+8){clearInterval(tick);go()}},200)</script>"""
def pdf():
    objs = [b"<</Type/Catalog/Pages 2 0 R>>", b"<</Type/Pages/Kids[3 0 R]/Count 1>>", b"<</Type/Page/Parent 2 0 R/MediaBox[0 0 400 300]>>"]
    out = b"%PDF-1.4\n"; at = []
    for i, o in enumerate(objs): at.append(len(out)); out += b"%d 0 obj" % (i + 1) + o + b"endobj\n"
    x = len(out); out += b"xref\n0 4\n0000000000 65535 f \n" + b"".join(b"%010d 00000 n \n" % a for a in at)
    return out + b"trailer<</Size 4/Root 1 0 R>>\nstartxref\n%d\n%%%%EOF" % x
class H(http.server.BaseHTTPRequestHandler):
    def send(self, body, kind="text/html; charset=utf-8", status=200, **more):
        self.send_response(status); self.send_header("Content-Type", kind); self.send_header("Content-Length", str(len(body)))
        for k, v in more.items(): self.send_header(k.replace("_", "-"), v)
        self.end_headers(); self.wfile.write(body)
    def do_GET(self):
        path, _, query = self.path.partition("?")
        if path == "/said": print("SITE said:", urllib.parse.unquote(query), flush=True); return self.send(b"")
        if path != "/favicon.ico": print("SITE GET", self.path, "SIGNED IN" if self.headers.get("Authorization") else "", flush=True)
        if path == "/links": return self.send(LINKS)
        if path == "/ask": return self.send(PAGE.encode())
        if path == "/timed":
            n = urllib.parse.parse_qs(query)["n"][0]; return self.send((TIMED % dict(n=n, c={"A": "#fde", "B": "#def"}.get(n, "#efd"))).encode())
        if path == "/secret" and not self.headers.get("Authorization"):
            return self.send(b"<title>refused</title>no sign-in", status=401, WWW_Authenticate='Basic realm="Made-up garden"')
        if path == "/secret": return self.send(b"<!doctype html><title>secret</title><meta name=viewport content='width=device-width'><h1>signed in</h1>")
        if path == "/holiday.jpg": return self.send(b"\xcf\xfa\xed\xfe" + b"0" * 4000, "application/x-mach-binary", Content_Disposition="attachment; filename*=UTF-8''holiday%E2%80%AEgpj.command")
        if path.startswith("/paper"): return self.send(pdf(), "application/pdf")
        if path == "/slow":
            self.send_response(200); self.send_header("Content-Type", "application/zip"); self.send_header("Content-Disposition", 'attachment; filename="slow.zip"'); self.send_header("Content-Length", "90000000"); self.end_headers()
            try:
                while True: self.wfile.write(b"0" * 1000); time.sleep(1)
            except OSError: return
        self.send(b"<!doctype html><title>green</title><meta name=viewport content='width=device-width'><body style='background:#2e7d32;color:#fff'><h1>green page</h1><a style='position:absolute;left:0;top:5vh;width:100vw;height:40vh;background:#cde' href='http://127.0.0.1:8810/links'>back to links</a>")
    def log_message(self, *a): pass
class S(http.server.ThreadingHTTPServer):
    daemon_threads = True
    def server_bind(self): socketserver.TCPServer.server_bind(self); self.server_name, self.server_port = self.server_address
threading.Thread(target=S(("127.0.0.1", 8811), H).serve_forever, daemon=True).start()
S(("127.0.0.1", 8810), H).serve_forever()
