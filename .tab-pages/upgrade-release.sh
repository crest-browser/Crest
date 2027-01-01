# Opens tabs in one published Mac build, opens the same library with a later one, and looks at Back and Forward.
set -uo pipefail
here="$PWD/.tab-pages"; cd "$RUNNER_TEMP"; read -r from to <<< "$TAGS"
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
shows() { ./ax "$pid" state >/dev/null; sleep 1; echo "SHOWS $1: $(./ax "$pid" dump | grep -oE "Page [a-z]+[0-9]+|Entries [0-9]+[a-z ]*" | sort | uniq -c | tr '\n' ';')"; echo "  asked $(tr '\n' ' ' < web.log | sed 's/asked //g')"; : > web.log; }
open_tab() { key 'keystroke "t" using command down'; sleep 2; key "keystroke \"127.0.0.1:8123/$1/1\""; key 'key code 36'; sleep 4; ./ax "$pid" state > /dev/null; sleep 1; }
next() { click "Next page"; sleep 2; ./ax "$pid" state >/dev/null; }
back() { key 'keystroke "[" using command down'; sleep 3; }
forward() { key 'keystroke "]" using command down'; sleep 3; }
files() { echo "FILES $1: old $(find "$HOME/Library/Application Support/Crest"* -name '*.webarchive-state' 2>/dev/null | wc -l), history $(find "$HOME/Library/Application Support/Crest"* -type f -ipath '*histor*' 2>/dev/null | wc -l)"; }
quit() { key 'keystroke "q" using command down'; gone; }
use before; launch before; shot first; open_tab a; next; next; open_tab b; open_tab c; next; shows "c2 open"; quit; files "before quit"
use after; launch updated; files "first launch"; shows updated; shot updated; click "Page a3"; sleep 4; shows "a, expect a3"; back; shows "a back, expect a2"; back; shows "a back, expect a1"; forward; shows "a forward, expect a2"
click "Page c2"; sleep 4; shows "c, expect c2"; back; shows "c back, expect c1"; next; next; shows "c on, expect c3"; quit; files "after quit"
launch restarted; click "Page c3"; sleep 4; shows "c, expect c3"; back; shows "c back, expect c2"; next; next; shows "c on, expect c4"; sleep 3; kill -9 "$pid"; sleep 3; files "forced end"
launch forced; shot forced; osascript -e 'tell application "System Events" to tell (first process whose unix id is '"$pid"') to click (first button of window 1 whose name is "Reopen")'; sleep 12; ./ax "$pid" find Reopen | head -3; shot reopened; click "Page c4"; sleep 4; shows "c, expect c4"; back; shows "c back, expect c3"; click "Page b1"; sleep 4; shows "b, expect b1"; shot end; quit
ls ~/Library/Logs/DiagnosticReports 2>/dev/null; exit 0
