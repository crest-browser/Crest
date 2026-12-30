import http.server, sys
PAGE = b"<title>Quiet</title><body style='font:20px sans-serif'>Quiet page"
BUSY = b"<title>Busy</title><body>Busy page<script>let n=0;setInterval(()=>{n++;document.title='Busy '+n;if(n%5==0)history.replaceState(null,'','/busy?'+n)},100)</script>"
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        body = BUSY if self.path.startswith("/busy") else PAGE
        self.send_response(200); self.send_header("Content-Type", "text/html"); self.send_header("Content-Length", str(len(body))); self.end_headers(); self.wfile.write(body)
    def log_message(self, *a): pass
http.server.ThreadingHTTPServer(("127.0.0.1", 8123), H).serve_forever()
