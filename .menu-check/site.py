"""A made-up page on port 8124: pale head, dark body, and a mark at its foot."""
import http.server
BODY = b"""<!doctype html><meta name=viewport content="width=device-width,viewport-fit=cover"><title>Harbor Notes</title><style>body{margin:0;background:#04260f;color:#dfe8c8;font:18px system-ui}header{background:#f6f1e4;color:#04260f;padding:60px 20px 16px;font-weight:700}p{padding:0 20px;line-height:1.6}h1{color:#cde45b;text-align:center}</style>
<header>Harbor Notes</header><h1>Harbor</h1>""" + b"<p>Boats leave at dawn and come home with the tide. The keeper writes down the wind, the light and the names.</p>" * 14
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        ok = self.path == "/harbor"; self.send_response(200 if ok else 404); self.send_header("Content-Type", "text/html"); self.end_headers()
        if ok: self.wfile.write(BODY)
    def log_message(self, *a): pass
http.server.ThreadingHTTPServer(("127.0.0.1", 8124), H).serve_forever()
