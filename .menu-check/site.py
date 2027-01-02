"""Made-up pages on port 8124 that show their own scale."""
import http.server
STYLE = "body{margin:0;background:#f6f1e4;color:#04260f;font:13px/1.5 system-ui}main{padding:84px 20px 40px}h1{font:700 26px system-ui;margin:0 0 6px}input{font:13px system-ui;width:210px;padding:9px 10px;border:1px solid #9a9;border-radius:8px;background:#fff}button{font:600 13px system-ui;padding:9px 12px;border:0;border-radius:8px;background:#04260f;color:#fff}"
VIEW = {"/form": "<meta name=viewport content='width=device-width,initial-scale=1'>", "/next": "<meta name=viewport content='width=device-width,initial-scale=1'>", "/wide": "", "/locked": "<meta name=viewport content='width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no'>", "/late": "<meta name=viewport content='width=device-width,initial-scale=1'>"}
LATE = "<script>setTimeout(()=>{const m=document.querySelector('meta[name=viewport]');m.remove();const n=document.createElement('meta');n.name='viewport';n.content='width=device-width,initial-scale=1,viewport-fit=cover';document.head.append(n)},700)</script>"
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        ok = self.path in VIEW; self.send_response(200 if ok else 404); self.send_header("Content-Type", "text/html; charset=utf-8"); self.end_headers()
        if not ok: return
        text = "<p>Boats leave at dawn and come home with the tide. The keeper writes down the wind, the light and the names.</p>" * 9
        self.wfile.write(f"<!doctype html><html><head><title>Harbor Notes {self.path[1:]}</title>{VIEW[self.path]}<style>{STYLE}</style></head><body><main><h1>Harbor Notes</h1><p>One short letter every Sunday.</p><p><input type=email placeholder='Your email'> <button>Join</button></p><p id=s>scale</p><p><a href=/next>Next page</a></p>{text}</main><script>setInterval(()=>{{const t='scale '+visualViewport.scale.toFixed(2)+' '+location.pathname;if(s.textContent!==t)s.textContent=t}},150)</script>{LATE if self.path == '/late' else ''}</body></html>".encode())
    def log_message(self, *a): pass
http.server.ThreadingHTTPServer(("127.0.0.1", 8124), H).serve_forever()
