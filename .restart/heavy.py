import http.server, socketserver, sys, time
log = open(sys.argv[1], "a", buffering=1)
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if not self.path.startswith("/t/"): self.send_response(404); self.end_headers(); return
        log.write(f"{time.time():.2f} {self.path}\n"); n = self.path[3:]
        body = ("<!doctype html><title>Tab %s</title><h1>Tab %s</h1><script>const keep=Array.from({length:3e5},(_,i)=>'row '+i);for(let i=0;i<2000;i++){const p=document.createElement('p');p.textContent=keep[i]+' of a made-up page with some words in it';document.body.append(p)}</script>" % (n, n)).encode()
        self.send_response(200); self.send_header("Content-Type", "text/html"); self.send_header("Content-Length", str(len(body))); self.end_headers(); self.wfile.write(body)
    def log_message(self, *a): pass
class S(socketserver.ThreadingMixIn, socketserver.TCPServer): daemon_threads = True; allow_reuse_address = True
S(("127.0.0.1", 8123), H).serve_forever()
