import http.server, threading, time
PAGE = b"""<!doctype html><meta name=viewport content="width=device-width"><title>links</title><style>body{margin:0;font:20px system-ui}a,p,input{position:absolute;left:5vw;width:90vw;height:12vh;box-sizing:border-box;margin:0}a{background:#cde}p{font:9vh system-ui;background:#eee}</style>
<a style="top:5vh" href="http://localhost:8811/green">linked page</a><p style="top:25vh">pineapple</p><input style="top:45vh" value="words"><a style="top:65vh" href="mailto:someone@made-up.example">mail link</a>"""
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path in ("/links", "/green"): print("SITE", self.server.server_port, "GET", self.path, "REFERER", self.headers.get("Referer"), flush=True)
        self.send_response(200); self.send_header("Content-Type", "text/html"); self.end_headers()
        self.wfile.write(PAGE if self.path.startswith("/links") else b"<!doctype html><title>green</title><body style='background:#2e7d32'>green page<a style='position:absolute;left:0;top:5vh;width:100vw;height:40vh;background:#cde' href='http://127.0.0.1:8810/links'>back to links</a>")
    def log_message(self, *a): pass
class S(http.server.ThreadingHTTPServer):
    def server_bind(self): __import__('socketserver').TCPServer.server_bind(self); self.server_name, self.server_port = self.server_address
for p in (8810, 8811): threading.Thread(target=S(("127.0.0.1", p), H).serve_forever, daemon=True).start()
while True: time.sleep(60)
