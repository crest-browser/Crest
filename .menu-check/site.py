"""A made-up site on ports 8810 and 8811 for comparing two published builds. Prints what it was asked for and by which engine."""
import http.server, os, pathlib, socketserver, sys, threading, time, urllib.parse
BASE = '<!doctype html><meta name=viewport content="width=device-width"><title>%s</title><style>body{margin:0;font:20px system-ui}a,button,p,input,img,video,textarea{position:absolute;left:5vw;width:90vw;height:10vh;box-sizing:border-box;margin:0;font:20px system-ui}a{background:#cde}p{font-size:9vh!important;line-height:10vh}</style>'
def rows(title, *items):
    return BASE % title + "".join(i.replace(" ", f" style=\"top:{2 + n * 12}vh\" ", 1) if " " in i.split(">")[0] else i.replace(">", f" style=\"top:{2 + n * 12}vh\">", 1) for n, i in enumerate(items)) + "<script>function said(w,a){fetch('/said?'+encodeURIComponent(w+' = '+a))}</script>"
B = lambda label, js: f"<button onclick=\"{js}\">{label}</button>"
PAGES = {
 "links": rows("links", "<a href='http://localhost:8811/green'>linked page</a>", "<p x>pineapple</p>", "<input value='wrods'>", "<a href='mailto:someone@made-up.example'>mail link</a>", "<img src='/dot.svg'>", "<video controls></video>"),
 "ask": rows("ask", B("alert", "said('alert',alert('The page has a message.'))"), B("confirm", "said('confirm',confirm('Go ahead?'))"), B("prompt", "said('prompt',prompt('Your colour?','green'))"), "<a href='mailto:someone@made-up.example'>mail link</a>", B("place", "navigator.geolocation.getCurrentPosition(p=>said('place','given'),e=>said('place',e.code))"), B("notes", "Notification.requestPermission().then(a=>said('notes',a))"), B("microphone", "navigator.mediaDevices.getUserMedia({audio:true}).then(()=>said('microphone','given'),e=>said('microphone',e.name))"), B("window", "said('window',!!window.open('/green','_blank','width=500,height=400'))")),
 "files": rows("files", "<a href='/holiday'>risky file</a>", "<a href='/slow'>slow file</a>", "<a href='/secret'>sign-in</a>"),
 "form": rows("form", "<form method=post action=/posted><button>send it</button></form>".replace("<button>", "<button type=submit style='top:2vh'>")),
 "posted": rows("posted", "<p x>the form arrived</p>"),
 "green": "<!doctype html><title>green</title><body style='background:#2e7d32;color:#fff'><h1>green page</h1>",
 "leave": BASE % "leave" + """<textarea style="top:5vh;height:45vh"></textarea><a style="top:55vh;height:18vh" href="/green">same site</a><a style="top:77vh;height:18vh" href="http://localhost:8811/green">other site</a>
<script>addEventListener('beforeunload',e=>{if(document.querySelector('textarea').value){e.preventDefault();e.returnValue='x'}})</script>""",
}
class H(http.server.BaseHTTPRequestHandler):
    def send(self, body, kind="text/html; charset=utf-8", status=200, **more):
        self.send_response(status); self.send_header("Content-Type", kind); self.send_header("Cache-Control", "no-store"); self.send_header("Content-Length", str(len(body)))
        for k, v in more.items(): self.send_header(k.replace("_", "-"), v)
        self.end_headers(); self.wfile.write(body)
    def do_POST(self): self.rfile.read(int(self.headers.get("Content-Length") or 0)); self.answer("POST")
    def do_GET(self): self.answer("GET")
    def answer(self, method):
        path, _, query = self.path.partition("?"); name = path.strip("/"); agent = "Chromium" if "Chrome/" in self.headers.get("User-Agent", "") else "WebKit"
        try:
            if name == "said": print("SITE said", urllib.parse.unquote(query), flush=True); return self.send(b"")
            if name == "dot.svg": return self.send(b"<svg xmlns='http://www.w3.org/2000/svg' width='600' height='80'><rect width='600' height='80' fill='#d84'/></svg>", "image/svg+xml")
            if "." in name or "icon" in name: return self.send(b"", status=404)
            print("SITE", method, name, agent, "SIGNED IN" if self.headers.get("Authorization") else "", flush=True)
            if name == "secret" and not self.headers.get("Authorization"): return self.send(b"<title>refused</title>no sign-in", status=401, WWW_Authenticate='Basic realm="Made-up garden"')
            if name == "holiday": return self.send(b"\xcf\xfa\xed\xfe" + b"0" * 4000, "application/x-mach-binary", Content_Disposition='attachment; filename="holiday.command"')
            if name == "slow":
                self.send_response(200); self.send_header("Content-Type", "application/zip"); self.send_header("Content-Disposition", 'attachment; filename="slow.zip"'); self.send_header("Content-Length", "90000000"); self.end_headers()
                while True: self.wfile.write(b"0" * 1000); time.sleep(1)
            self.send(PAGES.get(name, PAGES["green"]).encode())
        except OSError: pass
    def log_message(self, *a): pass
class S(socketserver.ThreadingMixIn, socketserver.TCPServer): daemon_threads = True; allow_reuse_address = True
for p in (8810, 8811): threading.Thread(target=S(("127.0.0.1", p), H).serve_forever, daemon=True).start()
while True: time.sleep(60)
