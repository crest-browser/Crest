# Pages a/1, a/2 …: each links to the next, says its history length, and every request is logged.
import http.server, socketserver, sys, time, re
log = open(sys.argv[1], "a", buffering=1)
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        m = re.fullmatch(r"/([a-z]+)/(\d+)", self.path)
        if not m: self.send_response(404); self.end_headers(); return
        log.write(f"asked {self.path}\n"); name, n = m[1], int(m[2])
        body = f"<!doctype html><title>Page {name}{n}</title><meta name=viewport content='width=device-width'><body style='font:600 34px system-ui;padding:60px;background:#f3ead8;color:#2b2622'><h1>Page {name}{n}</h1><p id=l></p><a href='/{name}/{n+1}'>Next page</a><div style='height:200vh'></div><script>l.textContent='Entries '+history.length+(opener?' with opener':'')</script>".encode()
        self.send_response(200); self.send_header("Content-Type", "text/html"); self.send_header("Content-Length", str(len(body))); self.end_headers(); self.wfile.write(body)
    def log_message(self, *a): pass
class S(socketserver.ThreadingMixIn, socketserver.TCPServer): daemon_threads = True; allow_reuse_address = True
S(("127.0.0.1", 8123), H).serve_forever()
