"""site.py <log>: ten different still pages, and a relay for browserbench.org whose pages report their own result."""
import http.server, socketserver, sys, urllib.request, urllib.error, threading
LOG = sys.argv[1]
WORDS = "river stone cloud garden window letter market bridge summer paper winter candle forest engine harbor".split()
def article(n):
    para = lambda i: "<p>" + " ".join(WORDS[(n * 7 + i * 3 + k * k) % len(WORDS)] for k in range(90)) + ".</p>"
    pics = "".join(f'<svg width="320" height="180" viewBox="0 0 320 180"><rect width="320" height="180" fill="hsl({n*36+i*20},60%,70%)"/><circle cx="{60+i*20}" cy="90" r="50" fill="hsl({n*36+i*50},70%,45%)"/></svg>' for i in range(6))
    return (f'<!doctype html><html lang="en"><meta charset="utf-8"><title>Article {n}</title><link rel="icon" href="data:,"><style>body{{font:17px system-ui;max-width:760px;margin:40px auto}}</style><h1>Article {n}</h1>{pics}'
            + "".join(para(i) for i in range(60)) + f"<script>fetch('/seen?{n}',{{cache:'no-store'}})</script></html>").encode()
REPORT = b"""<script>(()=>{const say=(k,v)=>fetch('/report',{method:'POST',body:k+' '+v}).catch(()=>{});let last='';addEventListener('error',e=>say('error',e.message));
const go=()=>{const p=location.pathname;let t='';
if(/Speedometer/.test(p)){t=(document.querySelector('#result-number')?.textContent||'').trim()+' +- '+(document.querySelector('#confidence-number')?.textContent||'').trim();if(!/^[\\d.]+/.test(t))t='';}
else if(/JetStream/.test(p)){const s=document.querySelector('#result-summary');t=s&&/score/i.test(s.innerHTML)?s.innerText.replace(/\\s+/g,' ').trim():'';if(!t&&!window.__go&&globalThis.JetStream&&document.querySelector('.button,#status a')){window.__go=1;setTimeout(()=>JetStream.start(),3000);}if(t){const d=[...document.querySelectorAll('.benchmark')].map(b=>(b.querySelector('h3')?.innerText||'')+'='+(b.querySelector('.score')?.innerText||'')).join(';');t+=' | '+d;}}
else if(/MotionMark/.test(p)){if(!window.__go&&window.benchmarkController){window.__go=1;setTimeout(()=>{say('motion','start '+innerWidth+'x'+innerHeight+' dpr '+devicePixelRatio);benchmarkController.startBenchmark()},4000);}
const s=document.querySelector('#results .score');t=(s?.textContent||'').trim();if(t){t+=' | '+(document.querySelector('#results .confidence')?.textContent||'')+' '+[...document.querySelectorAll('#results-score tr,#results-header tr')].map(r=>r.innerText.replace(/\\s+/g,' ')).join(';');}}
if(t&&t!==last){last=t;say('RESULT',p+' '+t);}};
let ticks=0;setInterval(()=>{if(++ticks%30===0&&!last)say('alive',location.pathname+' '+document.visibilityState+' '+innerWidth+'x'+innerHeight+' '+(document.body?.innerText||'').replace(/\\s+/g,' ').slice(0,160));go()},2000);})()</script>"""
cache = {}
class H(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    def send(self, code, kind, body):
        self.send_response(code); self.send_header("Content-Type", kind); self.send_header("Content-Length", str(len(body))); self.send_header("Cache-Control", "no-store" if kind.startswith("text/html") else "max-age=3600"); self.end_headers(); self.wfile.write(body)
    def note(self, text):
        with open(LOG, "a") as f: f.write(text + "\n")
    def do_GET(self):
        p = self.path
        if p.startswith("/a/"): return self.send(200, "text/html", article(int(p[3:].split("?")[0])))
        if p.startswith("/link"): return self.send(200, "text/html", b"<!doctype html><title>Links</title><a href='/a/7?peek' style='position:fixed;inset:0;display:grid;place-items:center;font:80px system-ui'>Open the article</a><script>fetch('/seen?50',{cache:'no-store'})</script>")
        if p.startswith("/seen"): self.note("seen " + p[6:]); return self.send(200, "text/plain", b"ok")
        if p.startswith("/favicon"): return self.send(404, "text/plain", b"")
        key = p.split("?")[0]
        if key.count("/") == 2 and key.endswith("/"): self.note("GET " + key)
        if key not in cache:
            try:
                with urllib.request.urlopen(urllib.request.Request("https://browserbench.org" + key, headers={"User-Agent": "Mozilla/5.0"}), timeout=60) as r: cache[key] = (200, r.headers.get("Content-Type", "application/octet-stream"), r.read())
            except urllib.error.HTTPError as e: cache[key] = (e.code, "text/plain", b""); self.note(f"missing {e.code} {key}")
            except Exception as e: self.note(f"failed {key} {e}"); return self.send(502, "text/plain", b"")
        code, kind, body = cache[key]
        if kind.startswith("text/html") and b"<head" in body[:4000].lower() and key.count("/") <= 2:
            i = body.lower().index(b"<head"); i = body.index(b">", i) + 1; body = body[:i] + REPORT + body[i:]
        self.send(code, kind, body)
    def do_POST(self):
        self.note(self.rfile.read(int(self.headers["Content-Length"])).decode()); self.send(200, "text/plain", b"ok")
    def log_message(self, *a): pass
# HTTPServer looks its own name up on the network, which makes macOS ask a question over the browser.
class S(socketserver.ThreadingMixIn, socketserver.TCPServer): daemon_threads = True; allow_reuse_address = True; request_queue_size = 128
S(("127.0.0.1", 8123), H).serve_forever()
