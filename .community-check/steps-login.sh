# Logins typed into the address field (2288): what Return does with them, what a local device gets, and when suggestions are asked for.
cat > box.py <<'P'
# A page that asks for a name and password, as a router does, over http only.
import base64, http.server
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        ok = self.headers.get("Authorization") == "Basic " + base64.b64encode(b"admin:pw").decode()
        print("BOX", self.headers.get("Host"), self.path, "signed in" if ok else "no login", flush=True)
        self.send_response(200 if ok else 401)
        if not ok: self.send_header("WWW-Authenticate", 'Basic realm="box"')
        self.send_header("Content-Type", "text/html"); self.end_headers(); self.wfile.write(b"<!doctype html><title>router box</title><h1>router page, signed in" if ok else b"<h1>refused")
    def log_message(self, *a): pass
    def handle(self):
        try: super().handle()
        except Exception as e: print("BOX broken request", type(e).__name__, flush=True)
http.server.ThreadingHTTPServer(("0.0.0.0", 8899), H).serve_forever()
P
python3 box.py > box.log 2>&1 & sleep 1
lan=$(ipconfig getifaddr en0 || ipconfig getifaddr en1); echo "LAN ${lan:-none}"; curl -s -o /dev/null -w "box by hand %{http_code}\n" -u admin:pw "http://127.0.0.1:8899/hand"
wins() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get name of every window" 2>&1; }
rows() { ./ax "$pid" dump | grep -iE "palette" | cut -c1-170 | sort -u | head -${1:-14}; }
try() { # try <picture> <text>: types it, looks at the list, presses Return and looks at the page
  before=$(wc -l < box.log); key 'key code 53'; sleep 0.5; key 'keystroke "t" using command down'; sleep 2; key "keystroke \"$2\""; sleep 2; shot "$1-typed"; echo "TRY $VERSION [$2]"; rows
  key 'key code 36'; sleep 7; shot "$1-after"; ./ax "$pid" state > /dev/null; sleep 1
  echo "  AFTER windows: $(wins) | address: $(./ax "$pid" dump | grep -iE "address|omnibox" | cut -c1-200 | sort -u | head -3 | tr '\n' ';') | page: $(./ax "$pid" state | grep -oE "router page, signed in|red page|green page|refused|can.t be reached|can.t (open|connect)[^|]{0,40}|ERR_[A-Z_]+|DuckDuckGo" | sort | uniq -c | tr -s ' \n' ' ') | box: $(tail -n +$((before + 1)) box.log | sort | uniq -c | tr -s ' \n' ' ')"; }
shot() { screencapture -x -o -l "$win" "out/$1.png"; } # the window alone, without the Mac's own questions beside it
launch login
try 01-printer 'user:secret@printer'
try 02-split 'user:pa/ss@host'
try 03-badport 'user:secret@printer:bad'
try 04-loop 'admin:pw@127.0.0.1:8899/loop'
try 05-localhost 'admin:pw@localhost:8899/name'
[ -n "$lan" ] && try 06-lan "admin:pw@$lan:8899/lan"
try 07-http 'http://admin:pw@127.0.0.1:8899/typed'
try 08-ssh 'ssh://user:pass@server'; key 'key code 53'; sleep 1; key 'key code 53'; sleep 1; key 'key code 53'; sleep 1
try 09-plain '127.0.0.1:8810/red'
try 10-words 'note:call bob@noon'
try 11-mail 'from:boss@company.com'
try 12-site 'site:medium.com/@username'
try 13-npm 'npm:@types/node'
try 14-pkg 'github:vercel/next.js@canary'
echo "--- a login on the clipboard"; printf 'user:secret@printer' | pbcopy; key 'key code 53'; key 'keystroke "t" using command down'; sleep 3; shot 15-clipboard; rows; key 'key code 53'; sleep 1; key 'key code 53'; printf x | pbcopy
echo "--- Quick Window"; key 'key code 53'; osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid)" -e 'repeat with m in menu bar items of menu bar 1' -e 'if exists menu item "New Quick Window" of menu 1 of m then click menu item "New Quick Window" of menu 1 of m' -e 'end repeat' -e 'end tell' 2>&1 | tail -1
sleep 4; key 'keystroke "user:secret@printer"'; sleep 2; shot 20-quick-typed; key 'key code 36'; sleep 6; shot 21-quick-after; echo "QUICK $(wins)"; key 'keystroke "w" using command down'; sleep 2
echo "--- suggestions"; key 'keystroke "," using command down'; sleep 4; ./ax "$pid" state >/dev/null; sleep 1; click "Search" ; sleep 2; screencapture -x out/30-settings.png; ./ax "$pid" dump | grep -i suggest | head; ./ax "$pid" switches | head -12; click "default-search-suggestions"; sleep 2; echo "after the click:"; ./ax "$pid" switches | head -12; screencapture -x out/31-settings-on.png; key 'keystroke "w" using command down'; sleep 2
ask() { key 'key code 53'; sleep 0.5; key 'keystroke "t" using command down'; sleep 2; key "keystroke \"$2\""; sleep 3; shot "$1"; echo "ASK $VERSION [$2] suggestions shown: $(./ax "$pid" dump | grep -ciE "suggestion")"; rows 20; key 'key code 53'; sleep 0.6; key 'key code 53'; sleep 0.6; }
ask 40-weather weather; ask 41-partial 'john:pass'; ask 42-time 'meeting 10:30'; ask 43-dots 'node.js'
echo "--- where a typed login is kept"; sleep 3; for w in "admin:pw@" "user:secret@"; do echo "KEPT $VERSION $w"; grep -rlaF "$w" "$HOME/Library/Application Support" "$HOME/Library/Containers" "$PWD/profile-login" 2>/dev/null | sed "s|$HOME|~|" | head -12; done
echo "ENDED still running: $(ps -o pid= -p "$pid")"; ls ~/Library/Logs/DiagnosticReports 2>/dev/null | grep -i crest; cat box.log; kill $pid; ls out | wc -l; exit 0
