# Pages a/1, a/2 …: each links to the next, says its history length, and every request is logged.
import http.server, socketserver, sys, time, re
log = open(sys.argv[1], "a", buffering=1)
ADS = """<!doctype html><title>Ad test</title><body style='font:600 28px system-ui;padding:50px;background:#f3ead8'><h1>Ad test</h1><p id=c>Control waits</p><p id=a>Ad waits</p><p id=x>Adnxs waits</p><p id=y>Taboola waits</p><p id=t>Tracker waits</p><p id=h>Banner waits</p>
<div class="AdSense ad-banner ad_banner adsbygoogle" id=b style="height:40px;background:#c33">advert</div><script>
const go=(u,i,n)=>{const s=document.createElement('script');s.onload=()=>document.getElementById(i).textContent=n+' loaded';s.onerror=()=>document.getElementById(i).textContent=n+' blocked';s.src=u;document.head.append(s)};
go('https://ajax.googleapis.com/ajax/libs/jquery/3.7.1/jquery.min.js','c','Control');
go('https://ads.pubmatic.com/AdServer/js/showad.js','a','Ad');go('https://acdn.adnxs.com/ast/ast.js','x','Adnxs');go('https://cdn.taboola.com/libtrc/msn/loader.js','y','Taboola');
go('https://bat.bing.com/bat.js','t','Tracker');
setTimeout(()=>{const b=document.getElementById('b');document.getElementById('h').textContent='Banner '+(getComputedStyle(b).display=='none'?'hidden':'shown')},4000);
</script>"""
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path.startswith("/ads"):
            log.write("asked /ads\n"); body = ADS.encode(); self.send_response(200); self.send_header("Content-Type", "text/html"); self.send_header("Content-Length", str(len(body))); self.end_headers(); self.wfile.write(body); return
        m = re.fullmatch(r"/([a-z]+)/(\d+)", self.path)
        if not m: self.send_response(404); self.end_headers(); return
        log.write(f"asked {self.path}\n"); name, n = m[1], int(m[2])
        body = f"<!doctype html><title>Page {name}{n}</title><meta name=viewport content='width=device-width'><body style='font:600 34px system-ui;padding:60px;background:#f3ead8;color:#2b2622'><h1>Page {name}{n}</h1><p id=l></p><a href='/{name}/{n+1}'>Next page</a><div style='height:200vh'></div><script>l.textContent='Entries '+history.length+(opener?' with opener':'')</script>".encode()
        self.send_response(200); self.send_header("Content-Type", "text/html"); self.send_header("Content-Length", str(len(body))); self.end_headers(); self.wfile.write(body)
    def log_message(self, *a): pass
class S(socketserver.ThreadingMixIn, socketserver.TCPServer): daemon_threads = True; allow_reuse_address = True
S(("127.0.0.1", 8123), H).serve_forever()
