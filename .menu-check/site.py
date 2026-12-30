# A small page: one button opens a window at once, one asks FedCM as Google's button does and tells how it was refused.
import http.server, socketserver, sys
PAGE = b"""<!doctype html><title>signin</title><style>body{margin:0;font:20px system-ui}button{position:absolute;left:10vw;width:60vw;height:14vh;font-size:24px}p{position:absolute;top:80vh;left:5vw}</style>
<button style="top:5vh" id=a>open now</button><button style="top:25vh" id=b>ask fedcm</button><button style="top:45vh" id=c>fedcm then open</button><p id=o>ready</p>
<script>
const say=t=>{o.textContent=t;navigator.sendBeacon('/said?'+encodeURIComponent(t))};
const pop=()=>window.open('/popup','signin','width=480,height=600,popup');
const ask=async()=>{const t=performance.now();try{await navigator.credentials.get({identity:{mode:'active',context:'signin',providers:[{configURL:'https://accounts.google.com/gsi/fedcm.json',clientId:'0-test.apps.googleusercontent.com',nonce:'n',params:{}}]}});return 'answered'}catch(e){return 'refused '+e.name+' / '+e.message+' / '+e.code+' / '+Math.round(performance.now()-t)+' ms / active '+navigator.userActivation?.isActive}};
say('has IdentityCredential '+('IdentityCredential' in window)+' '+navigator.userAgent);
a.onclick=()=>say('open now '+(pop()?'opened':'null'));
b.onclick=async()=>say('fedcm '+await ask());
c.onclick=async()=>{const r=await ask();say(r+' then '+(pop()?'opened':'null'))};
</script>"""
GSI = lambda fed: ("<!doctype html><title>gsi</title><script src='https://accounts.google.com/gsi/client'></script><div id=b style='margin:80px'></div><script>google.accounts.id.initialize({client_id:'0-test.apps.googleusercontent.com',callback:()=>{},use_fedcm_for_button:%s});google.accounts.id.renderButton(b,{theme:'outline',size:'large'})</script>" % fed).encode()
class H(http.server.BaseHTTPRequestHandler):
    def reply(self):
        self.send_response(200); self.send_header("Content-Type","text/html"); self.end_headers()
        self.wfile.write(PAGE if self.path=="/" else GSI("true") if self.path=="/fed" else GSI("false") if self.path=="/plain" else b"<!doctype html><title>popup</title><body style='background:#2e7d32;color:#fff'>popup page")
    def do_GET(self): print("SITE GET", self.path, flush=True); self.reply()
    def do_POST(self):
        from urllib.parse import unquote
        print("SITE POST", unquote(self.path), flush=True); self.rfile.read(int(self.headers.get("Content-Length") or 0)); self.reply()
    def log_message(self,*a): pass
class S(socketserver.ThreadingMixIn, socketserver.TCPServer): allow_reuse_address=True; daemon_threads=True
S(("127.0.0.1",8810),H).serve_forever()
