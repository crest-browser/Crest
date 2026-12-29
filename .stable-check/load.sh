set -uo pipefail
here="$PWD/.stable-check"; cd "$RUNNER_TEMP"
gh release download "$TAG" --dir dl --pattern 'Installer-*.dmg' || exit 1
mkdir -p mnt; hdiutil attach -nobrowse -readonly -quiet -mountpoint mnt dl/Installer-*.dmg; ditto mnt/Crest.app Crest.app; hdiutil detach -quiet mnt; app="$PWD/Crest.app"
echo "APP $VERSION $(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist") build $(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$app/Contents/Info.plist")"
swiftc -o ax "$here/ax.swift"; swiftc -o pointer "$here/pointer.swift"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$app"
main() { pgrep -f "^$app/Contents/MacOS/" | head -1; }

# Thirty loaded tabs, then a quit and three starts: time to a window, pages asked for, memory.
cat > heavy.py <<'P'
import http.server, socketserver, sys, time
log = open(sys.argv[1], "a", buffering=1)
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if not self.path.startswith("/t/"): self.send_response(404); self.end_headers(); return
        log.write(f"{time.time():.2f} {self.path}\n"); n = self.path[3:]
        body = ("<!doctype html><title>Tab %s</title><h1>Tab %s</h1><script>const keep=Array.from({length:3e5},(_,i)=>'row '+i);for(let i=0;i<2000;i++){const p=document.createElement('p');p.textContent=keep[i]+' of a made-up page with some words in it';document.body.append(p)}</script>" % (n, n)).encode()
        self.send_response(200); self.send_header("Content-Type", "text/html"); self.send_header("Content-Length", str(len(body))); self.end_headers(); self.wfile.write(body)
    def log_message(self, *a): pass
class S(socketserver.ThreadingMixIn, socketserver.TCPServer): daemon_threads = True; allow_reuse_address = True
S(("127.0.0.1", 8123), H).serve_forever()
P
: > web.log; python3 heavy.py web.log & sleep 1
id=load; defaults write "com.pauldavis.crest.isolated.$id" crest.onboarding.completed -bool YES
now() { python3 -c 'import time; print(f"{time.time():.2f}")'; }
key() { osascript -e 'tell application "System Events" to set frontmost of (first process whose unix id is '"$pid"') to true' -e "tell application \"System Events\" to $1"; }
shot() { screencapture -x "$1.png"; sips -Z 1300 -s format jpeg -s formatOptions 60 "$1.png" --out "$1.jpg" >/dev/null; echo "SHOT $VERSION-$1 $(base64 -i "$1.jpg" | tr -d '\n')"; }
memory() { echo "  $VERSION $1: all $(ps -axo rss,command | grep "$app" | grep -v grep | awk '{ s += $1 } END { print int(s/1024) " MB resident in " NR " processes" }'); $(for p in $(pgrep -f "^$app/Contents"); do sudo footprint $p 2>/dev/null | grep -m1 'phys_footprint:' | awk '{print $2, $3}'; done | awk '{ m = $1; if ($2 == "KB") m /= 1024; if ($2 == "GB") m *= 1024; s += m; if (m > top) top = m } END { print int(s) " MB footprint, largest " int(top) " MB" }'); cpu $(ps -axo %cpu,command | grep "$app" | grep -v grep | awk '{ s += $1 } END { print int(s) }')%"; }
launch() { t0=$(now); : > web.log; open -n --env CREST_ISOLATED_SESSION=1 --env "CREST_ISOLATED_PERSISTENCE_ID=$id" --env CREST_USE_IN_MEMORY_CREDENTIALS=1 "$app" --args -ApplePersistenceIgnoreState YES
  for _ in $(seq 600); do pid=$(main); [ -n "$pid" ] && ./pointer windows 2>/dev/null | grep -q " $pid " && break; sleep 0.1; done
  for _ in $(seq 300); do n=$(osascript -e 'tell application "System Events" to count windows of (first process whose unix id is '"${pid:-0}"')' 2>/dev/null); [ "${n:-0}" -gt 0 ] && break; sleep 0.1; done; echo "START $VERSION $1: a window after $(echo "$(now) - $t0" | bc) s"; }
quit() { t1=$(now); key 'keystroke "q" using command down'; for _ in $(seq 400); do kill -0 "$pid" 2>/dev/null || { echo "  quit in $(echo "$(now) - $t1" | bc) s"; sleep 3; return; }; sleep 0.1; done; echo "  STILL RUNNING"; kill -9 "$pid"; sleep 3; }
launch empty; sleep 12; memory empty
for i in $(seq 30); do key 'keystroke "t" using command down'; sleep 1; key "keystroke \"127.0.0.1:8123/t/$i\""; sleep 0.3; key 'key code 36'; sleep 2; done
echo "  pages asked for: $(awk '{print $2}' web.log | sort -u | wc -l | xargs)"; sleep 15; memory "30 tabs opened"; shot opened; quit
for n in 1 2 3; do launch "start$n"; sleep 5; memory "5 s"; sleep 25; memory "30 s"; sleep 30; memory "60 s"
  echo "  pages asked for $(wc -l < web.log | xargs), first after $(awk -v t="$t0" 'NR==1{printf "%.1f", $1-t}' web.log) s, last after $(awk -v t="$t0" 'END{printf "%.1f", $1-t}' web.log) s"; [ $n = 1 ] && shot relaunched; quit; done
ls "$HOME/Library/Logs/DiagnosticReports" 2>/dev/null | grep -i crest | sed 's/^/CRASH /'; echo "PASS: the script ran to its end"
