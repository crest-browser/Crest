# Two plain pages: /red links to /green, in flat colors a recording can tell apart.
import os, socketserver, time, urllib.parse
class H(socketserver.StreamRequestHandler):
    def handle(self):
        path = self.rfile.readline().split()[1].decode()
        cookie = ""
        while line := self.rfile.readline().strip().decode():
            if line.lower().startswith("cookie:"): cookie = line[7:].strip()
        if path in ("/signin", "/who", "/popup"): return self.account(path, cookie)
        if path in ("/slow", "/slowwhite"): time.sleep(5)
        if path == "/cmd" or path.startswith("/say/"):
            body = b""
            if path == "/cmd":
                try: body = open("cmd", "rb").read(); os.remove("cmd")
                except OSError: pass
            else: print("SAY", urllib.parse.unquote(path[5:]), flush=True)
            return self.wfile.write(b"HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\nCache-Control: no-store\r\nAccess-Control-Allow-Origin: *\r\nConnection: close\r\nContent-Length: %d\r\n\r\n" % len(body) + body)
        if path in ("/file", "/buttons", "/plain", "/sent"):
            print("ASK", path, flush=True)
            if path == "/file":
                body = b"report\n" * 100
                return self.wfile.write(b"HTTP/1.1 200 OK\r\nContent-Type: application/octet-stream\r\nContent-Disposition: attachment; filename=report.bin\r\nConnection: close\r\nContent-Length: %d\r\n\r\n" % len(body) + body)
            body = b"""<!doctype html><title>buttons</title><style>body{background:#1565c0;color:#fff;font:26px sans-serif;margin:40px}button{font-size:24px;margin:8px}</style><h1>Shared file</h1>
<button onclick="go('/file')">Download</button><button onclick="go('/plain')">Blank then page</button><button onclick="sendIt()">Send form</button><button onclick="open('').document.write('<title>written</title><h1>written page')">Written</button><p id=k>ready
<script>function go(u){const w=open('');k.textContent=w?'window opened':'window refused';if(w)setTimeout(()=>{w.location=u},300)}function sendIt(){const w=open('');w.document.write('<form method=post action=http://127.0.0.1:8810/sent>');w.document.forms[0].submit()}</script>""" if path == "/buttons" else b"<!doctype html><title>plain</title><h1>plain page</h1><p><a href='/buttons'>peek link</a>"
            return self.wfile.write(b"HTTP/1.1 200 OK\r\nContent-Type: text/html\r\nCache-Control: no-store\r\nConnection: close\r\nContent-Length: %d\r\n\r\n" % len(body) + body)
        if path == "/move":
            body = b"<!doctype html><title>move</title><body style='background:#c62828;color:#fff;font:40px sans-serif'><h1>moves in 6 s</h1><script>setTimeout(()=>location='/green',6000)</script>"
            return self.wfile.write(b"HTTP/1.1 200 OK\r\nContent-Type: text/html\r\nCache-Control: no-store\r\nConnection: close\r\nContent-Length: %d\r\n\r\n" % len(body) + body)
        if path == "/hot":
            body = b"<!doctype html><title>hot</title><body style='margin:0'><a href='https://www.hotstar.com/us' style='display:block;height:700px;font-size:60px'>Hotstar</a>"
            return self.wfile.write(b"HTTP/1.1 200 OK\r\nContent-Type: text/html\r\nConnection: close\r\nContent-Length: %d\r\n\r\n" % len(body) + body)
        if path == "/links":
            body = b"<!doctype html><title>links</title><style>body{background:#c62828;font:30px sans-serif;margin:90px}a{color:#fff}</style><p><a href='/slow'>slow link</a><p><a href='/form'>form link</a><p><a href='/green'>peek link</a>"
            return self.wfile.write(b"HTTP/1.1 200 OK\r\nContent-Type: text/html\r\nConnection: close\r\nContent-Length: %d\r\n\r\n" % len(body) + body)
        if path == "/form":
            print("ASK /form", flush=True)
            body = b"<!doctype html><title>form</title><style>body{background:#2e7d32;font:30px sans-serif;margin:90px}input{font-size:30px}</style><input aria-label=box oninput='document.title=\"typed \"+value'>"
            return self.wfile.write(b"HTTP/1.1 200 OK\r\nContent-Type: text/html\r\nConnection: close\r\nContent-Length: %d\r\n\r\n" % len(body) + body)
        if path in ("/big", "/note"):
            print("ASK", path, flush=True)
            head = "<!doctype html><meta name=viewport content='width=device-width,initial-scale=1'><style>body{margin:0;color:#fff;font:26px sans-serif}a{display:block;height:80vh;color:#fff;padding:24px;background:#c62828}</style>"
            body = (head + ("<title>reading</title><a href='/note'>note link</a>" if path == "/big" else "<title>note</title><body style='background:#2e7d32;padding:24px'><h1>note page</h1><p id=k>0<script>let n=0;setInterval(()=>k.textContent='open for '+(++n)+' s',1000)</script>")).encode()
            return self.wfile.write(b"HTTP/1.1 200 OK\r\nContent-Type: text/html\r\nCache-Control: no-store\r\nConnection: close\r\nContent-Length: %d\r\n\r\n" % len(body) + body)
        if path == "/vis":
            body = b"<!doctype html><title>vis</title><style>body{background:#c62828;color:#fff;font:30px sans-serif;margin:90px}</style><h1>page</h1><p id=k>0<script>const say=t=>fetch('/say/'+t);let n=0;setInterval(()=>k.textContent=++n,250);document.onvisibilitychange=()=>say('page '+document.visibilityState);say('page '+document.visibilityState)</script>"
            return self.wfile.write(b"HTTP/1.1 200 OK\r\nContent-Type: text/html\r\nConnection: close\r\nContent-Length: %d\r\n\r\n" % len(body) + body)
        name = path.strip("/") or "red"; color = {"red": "#c62828", "green": "#2e7d32", "white": "#ffffff", "blue": "#1565c0", "slow": "#2e7d32", "slowwhite": "#ffffff"}.get(name, "#777")
        body = f"<!doctype html><title>{name}</title><style>body{{background:{color};color:#fff;font:30px sans-serif;margin:90px}}a{{color:#fff}}</style><h1>{name} page</h1><p><a href='/green'>peek link</a>".encode()
        self.wfile.write(b"HTTP/1.1 200 OK\r\nContent-Type: text/html\r\nCache-Control: no-store\r\nConnection: close\r\nContent-Length: %d\r\n\r\n" % len(body) + body)
    def account(self, path, cookie):
        extra = b"Set-Cookie: who=paper-reader; Path=/\r\n" if path == "/signin" else b""
        signed = path == "/signin" or "who=" in cookie
        print("ASK", path, "cookie:", cookie or "none", flush=True)
        body = f"<!doctype html><title>{'Signed in' if signed else 'Signed out'}</title><style>body{{font:28px sans-serif;margin:70px}}button{{font-size:24px}}</style><h1>{'Signed in' if signed else 'Signed out'}</h1><p>{path}</p><p id=k></p><button onclick=\"open('/popup','p','width=520,height=420')\">open popup</button><script>if(location.pathname=='/signin')localStorage.k='kept';k.textContent='Local storage: '+(localStorage.k||'empty')</script>".encode()
        self.wfile.write(b"HTTP/1.1 200 OK\r\nContent-Type: text/html\r\nCache-Control: no-store\r\n" + extra + b"Connection: close\r\nContent-Length: %d\r\n\r\n" % len(body) + body)
class S(socketserver.ThreadingMixIn, socketserver.TCPServer): allow_reuse_address = True; daemon_threads = True
S(("127.0.0.1", 8810), H).serve_forever()
