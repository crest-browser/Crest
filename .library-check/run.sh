# Fills a library in one published Mac build, opens it with a later one, and looks whether everything is still there.
set -uo pipefail
here="$PWD/.library-check"; cd "$RUNNER_TEMP"; read -r from to <<< "$TAGS"
for v in before after; do t=$from; [ $v = after ] && t=$to; mkdir -p "$v"
  gh release download "$t" --repo crest-browser/Crest --pattern 'Installer-*.dmg' --dir "dmg-$v" || exit 1
  hdiutil attach -nobrowse -readonly -mountpoint "$PWD/mnt" dmg-$v/*.dmg >/dev/null; ditto mnt/Crest.app "$v/Crest.app"; hdiutil detach "$PWD/mnt" >/dev/null
  echo "$v $(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' -c 'Print CFBundleShortVersionString' "$v/Crest.app/Contents/Info.plist" | tr '\n' ' ')"; codesign --verify --deep "$v/Crest.app" && echo "  signature good"; done
bid=$(/usr/libexec/PlistBuddy -c "Print CFBundleIdentifier" before/Crest.app/Contents/Info.plist)
defaults write "$bid" crest.onboarding.completed -bool YES; defaults write "$bid" SUAutomaticallyUpdate -bool NO; defaults write "$bid" SUEnableAutomaticChecks -bool NO
swiftc -o ax "$here/ax.swift"; swiftc -o pointer "$here/pointer.swift"
use() { app="$RUNNER_TEMP/$1/Crest.app"; echo "--- app $1"; }
launch() { open -n "$app"; sleep 20; pid=$(pgrep -f "^$app/Contents/MacOS/" | head -1); echo "=== $1 (pid $pid)"; }
shot() { screencapture -x "$1.png"; sips -Z 1300 -s format jpeg -s formatOptions 60 "$1.png" --out "$1.jpg" >/dev/null; echo "SHOT $1 $(base64 -i "$1.jpg" | tr -d '\n')"; }
click() { at=$(./ax "$pid" find "$1" | sed -n "${2:-1}p"); [ -z "$at" ] && { echo "MISSING $1"; return; }; ./pointer click $at; sleep 2; }
key() { osascript -e 'tell application "System Events" to tell (first process whose unix id is '"$pid"') to set frontmost to true' -e "tell application \"System Events\" to $1"; }
: > web.log; python3 "$here/server.py" web.log & sleep 1
gone() { for _ in $(seq 150); do kill -0 "$pid" 2>/dev/null || { echo "  quit"; pid=; return; }; sleep 0.1; done; echo "  STILL RUNNING"; }
shows() { ./ax "$pid" state >/dev/null; sleep 1; echo "SHOWS $1: $(./ax "$pid" dump | grep -oE "Page [a-z]+[0-9]+|(Control|Ad|Adnxs|Taboola|Tracker|Banner) (loaded|blocked|hidden|shown|waits)|Pin (home|work)|Saved (one|two)|Plan one|Reading|Projects|Home|Work" | sort | uniq -c | tr '\n' ';')"; echo "  asked $(tr '\n' ' ' < web.log | sed 's/asked //g')"; : > web.log; }
open_tab() { key 'keystroke "t" using command down'; sleep 2; key "keystroke \"127.0.0.1:8123/$1/1\""; key 'key code 36'; sleep 4; ./ax "$pid" state > /dev/null; sleep 1; }
next() { click "Next page"; sleep 2; ./ax "$pid" state >/dev/null; }
back() { key 'keystroke "[" using command down'; sleep 3; }
forward() { key 'keystroke "]" using command down'; sleep 3; }
files() { echo "FILES $1: old $(find "$HOME/Library/Application Support/Crest"* -name '*.webarchive-state' 2>/dev/null | wc -l), history $(find "$HOME/Library/Application Support/Crest"* -type f -ipath '*histor*' 2>/dev/null | wc -l)"; }
quit() { key 'keystroke "q" using command down'; gone; }
reopen() { osascript -e 'tell application "System Events" to tell (first process whose unix id is '"$pid"') to click (first button of window 1 whose name is "Reopen")' >/dev/null 2>&1; sleep 10; }
lib() { find "$HOME/Library/Application Support" -name spaces.sqlite -not -path '*recovery*' 2>/dev/null | head -1 | sed 's|/Library/spaces.sqlite||'; }
keep() { python3 "$here/library.py" dump "$dir" > "dump-$1.txt"; if [ "$1" = before ]; then cut -c1-420 dump-before.txt | sed 's/^/KEPT /'; else grep -v '^open tab' dump-before.txt > x; grep -v '^open tab' "dump-$1.txt" > y; if diff x y > z; then echo "LIBRARY $1: SAME ($(wc -l < y) lines)"; else echo "LIBRARY $1: DIFFERENT"; cut -c1-900 z; fi; grep '^open tab' "dump-$1.txt"; fi; }
space() { key "key code $1 using control down"; sleep 4; }
check() { n=$1; space 18; shows "$n Home"; shot "$n-home"
  click "Page a3"; sleep 4; shows "$n a, expect a3"; back; shows "$n a back, expect a2"; back; shows "$n a back, expect a1"; forward; forward; shows "$n a forward, expect a3"
  key 'keystroke "y" using {command down, option down}'; sleep 3; shows "$n own shortcut, expect asked a3"
  click "Ad test"; sleep 9; echo "ADS $n: $(./ax "$pid" state | grep -oE "(Control|Ad|Adnxs|Taboola|Tracker|Banner) (loaded|blocked|hidden|shown|waits)" | sort -u | tr '\n' ';')"; shot "$n-ads"
  space 19; shows "$n Work"; shot "$n-work"; space 18; case $n in updated) click "Pin home"; sleep 2; click "Saved one"; sleep 3;; forced) click "Saved two"; sleep 3;; esac; echo "  saved tab and pin asked $(tr '\n' ' ' < web.log)"; : > web.log
  key 'keystroke "," using command down'; sleep 4; shot "$n-settings"; click "Shortcuts"; sleep 3; shot "$n-shortcuts"; ./ax "$pid" state | grep -E "Reload from Origin|Stop Loading" | head -8; key 'keystroke "w" using command down'; sleep 2; }
for u in https://ajax.googleapis.com/ajax/libs/jquery/3.7.1/jquery.min.js https://ads.pubmatic.com/AdServer/js/showad.js https://acdn.adnxs.com/ast/ast.js https://cdn.taboola.com/libtrc/msn/loader.js "https://bat.bing.com/bat.js"; do echo "REACHABLE $(curl -s -o /dev/null -w '%{http_code}' "$u") $u"; done
echo "127.0.0.1 ads.crest.test" | sudo tee -a /etc/hosts >/dev/null
use before; launch first; quit; dir=$(lib); echo "library ${dir/$HOME/~}"; python3 "$here/library.py" make "$dir" || exit 1
launch before; open_tab a; next; next; open_tab b; key 'keystroke "t" using command down'; sleep 2; key 'keystroke "http://ads.crest.test:8123/ads"'; key 'key code 36'; sleep 20; key 'keystroke "r" using command down'; sleep 8; check before; quit; keep before; find "$dir/.." -name "*.txt" -path "*lists*" -size +1k -exec ls -l {} + | awk '{print "LIST", $5, $NF}' | sed "s|/.*/||"
use after; launch updated; reopen; check updated; quit; keep updated
launch restarted; reopen; check restarted; click "Page b1"; sleep 3; next; shows "b on, expect b2"; sleep 3; kill -9 "$pid"; sleep 3; keep forced-end
launch forced; shot forced; reopen; click "Page b2"; sleep 4; shows "forced b, expect b2"; back; shows "forced b back, expect b1"; check forced; quit; keep forced
ls ~/Library/Logs/DiagnosticReports 2>/dev/null; exit 0
