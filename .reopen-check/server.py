import http.server, socketserver, sys, time, threading
start = time.time()
log = open(sys.argv[1], "a", buffering=1)
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/favicon.ico" or "touch-icon" in self.path:
            self.send_response(404); self.end_headers(); return
        log.write(f"{time.strftime('%H:%M:%S')} asked {self.path}\n")
        time.sleep(1.5)
        name = self.path.strip("/")
        body = f"<!doctype html><title>{name}</title><meta name=viewport content='width=device-width'><body style='font:600 44px system-ui;padding:60px;background:#f3ead8;color:#2b2622'>{name}".encode()
        self.send_response(200); self.send_header("Content-Type", "text/html"); self.send_header("Cache-Control", "no-store"); self.send_header("Content-Length", str(len(body))); self.end_headers(); self.wfile.write(body)
        log.write(f"{time.strftime('%H:%M:%S')} done {self.path}\n")
    def log_message(self, *a): pass
class S(socketserver.ThreadingMixIn, socketserver.TCPServer): daemon_threads = True; allow_reuse_address = True
S(("127.0.0.1", 8123), H).serve_forever()
