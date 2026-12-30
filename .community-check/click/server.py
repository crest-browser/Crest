import http.server, socketserver, sys, urllib.parse
log = open(sys.argv[1], "a", buffering=1)
PAGE = """<!doctype html><meta charset=utf-8><title>Page %s</title><style>body{margin:0;padding:380px 40px 40px;font:600 22px system-ui;background:#f3ead8;color:#2b2622}textarea,button,a,p{display:block;width:420px;height:60px;margin:0 0 20px;font:inherit;box-sizing:border-box}a{background:#cde;padding:16px}</style>
<textarea aria-label="Write here" placeholder="Write here"></textarea><button aria-label="Press here">Press here</button><a href="#x" aria-label="Follow here">Follow here</a><p id=blank>Blank ground</p>
<script>const say=(w)=>fetch('/say?'+encodeURIComponent('%s '+w),{keepalive:true});const t=document.querySelector('textarea');
for(const n of ['mousedown','click','contextmenu'])addEventListener(n,e=>say(n+' '+(e.target.ariaLabel||e.target.id||e.target.localName)),true);
t.onfocus=()=>say('box focus');t.oninput=()=>say('typed '+t.value);addEventListener('keydown',e=>{if(e.target!==t)say('key outside '+e.key)});
addEventListener('mouseup',()=>{const s=String(getSelection());if(s)say('selected '+s)});
document.querySelector('a').addEventListener('click',e=>e.preventDefault())</script>"""
KEYS = """<!doctype html><meta charset=utf-8><title>Keys</title><style>body{margin:0;padding:380px 40px 40px;font:600 22px system-ui;background:#f3ead8;color:#2b2622}textarea{display:block;width:420px;height:60px;font:inherit;box-sizing:border-box}</style>
<textarea aria-label="Write here" placeholder="Write here" autofocus></textarea><p id=got>Received:</p>
<script>const say=(w)=>fetch('/say?'+encodeURIComponent('PAGE '+w),{keepalive:true});const t=document.querySelector('textarea');t.focus();
addEventListener('mousedown',e=>say('mousedown '+(e.target.ariaLabel||e.target.localName)),true);
t.oninput=e=>{say('typed '+e.data);document.querySelector('#got').textContent='Received: '+t.value}</script>"""
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        path, _, query = self.path.partition("?")
        if path == "/say": log.write(urllib.parse.unquote(query) + "\n"); body = b""
        elif path in ("/nettle", "/"): body = b"<!doctype html><title>Nettle page</title><h1>Nettle page</h1>"
        elif path == "/keys": body = KEYS.encode()
        elif path.startswith("/p"): body = (PAGE % (path[2:], path[2:])).encode()
        else: self.send_response(404); self.end_headers(); return
        self.send_response(200); self.send_header("Content-Type", "text/html"); self.send_header("Content-Length", str(len(body))); self.end_headers(); self.wfile.write(body)
    def log_message(self, *a): pass
class S(socketserver.ThreadingMixIn, socketserver.TCPServer): daemon_threads = True; allow_reuse_address = True
S(("127.0.0.1", 8123), H).serve_forever()
