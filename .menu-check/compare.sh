# Runs one part of the comparison (PART: menus or questions) in one engine (ENGINE) of one published build (TAG).
set -uo pipefail
here="$PWD/.menu-check"; cd "$RUNNER_TEMP"; swiftc -o ax "$here/ax.swift"; swiftc -o pointer "$here/pointer.swift"
gh release download "$TAG" --repo crest-browser/Crest --pattern 'Installer-*.dmg' --dir dmg || exit 1
hdiutil attach -nobrowse -readonly -mountpoint "$PWD/mnt" dmg/*.dmg >/dev/null; app=/Applications/Crest.app; ditto mnt/Crest.app "$app"; hdiutil detach "$PWD/mnt" >/dev/null
echo "BUILD $(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$app/Contents/Info.plist") $ENGINE $PART"
key() { osascript -e 'tell application "System Events" to tell (first process whose unix id is '"$pid"') to set frontmost to true' -e "tell application \"System Events\" to $1" >/dev/null; }
frame() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get {position, size} of window ${1:-1}" 2>/dev/null | tr -d ','; }
spot() { read -r x y w h <<< "$(frame)"; ./pointer $1 $((x + w * $2 / 100)) $((y + h * $3 / 100)); sleep 2; }
nth() { spot ${2:-click} ${3:-65} $((11 + 114 * $1 / 10)); }   # the page's button number $1, from 0
shot() { screencapture -x "$1.png"; sips -Z 1100 -s format jpeg -s formatOptions 55 "$1.png" --out "$1.jpg" >/dev/null; echo "SHOT $1 $(base64 -i "$1.jpg" | tr -d '\n')"; }
click() { at=; for try in 1 2 3; do at=$(./ax "$pid" find "$1" | sed -n "${2:-1}p"); [ -n "$at" ] && break; sleep 1; done; [ -z "$at" ] && { echo "R   no \"$1\" to click"; return 1; }; ./pointer click $at; sleep 2; }
row() { at=$(./ax "$pid" item "$1" | head -1); [ -z "$at" ] && { echo "R   no row \"$1\""; key 'key code 53'; return 1; }; ./pointer click $at; sleep 4; }
tab() { key 'keystroke "t" using command down'; sleep 3; key "keystroke \"http://127.0.0.1:8810/$1\""; sleep 1; key 'key code 36'; sleep 5; }
go() { key 'keystroke "l" using command down'; sleep 1; key "keystroke \"http://$1\""; sleep 1; key 'key code 36'; sleep 5; }
quiet() { at=$(./ax "$pid" find "$1" | head -1); [ -n "$at" ] && { ./pointer click $at; sleep 2; }; true; }   # answers a question that may still be open
sidetab() { read -r x y w h <<< "$(frame)"; at=$(./ax "$pid" find "$1" | awk -v m=$((x + w / 5)) '$1 < m' | tail -1); [ -z "$at" ] && { echo "R   no tab $1"; return; }; ./pointer click $at; sleep 2; }
esc() { key 'key code 53'; sleep 2; }
ret() { key 'key code 36'; sleep 2; }
# What is asked now: the words and buttons of a question, wherever it shows.
asks() { ./ax "$pid" sheets > s.txt; ./ax "$pid" state > t.txt; echo "R $1: $( (sed 1d s.txt | sed 's/^ *//;s/FOCUSED/(focused)/'; grep -iE "wants|would like|allow|leave|stay on|send again|quit|sign in|deny|block|not now" t.txt | sed 's/^ *//;s/FOCUSED/(focused)/;s/SELECTED//') | tr -s ' ' | sort -u | tr '\n' ';')"; shot "$1"; }
menu() { echo "MENU $1"; ./ax "$pid" menu | sed 's/^/R /'; shot "menu-$1"; esc; }
start() { name="$1"; suite="com.pauldavis.crest.isolated.compare-$name"; defaults write "$suite" crest.onboarding.completed -bool YES
  open -n --env CREST_ISOLATED_SESSION=1 --env CREST_ISOLATED_PERSISTENCE_ID="compare-$name" --env CREST_USE_IN_MEMORY_CREDENTIALS=1 --env CREST_SHOWCASE_SESSION=1 "$app" --args "--user-data-dir=$PWD/profile-$name" --use-mock-keychain --no-first-run --no-default-browser-check -ApplePersistenceIgnoreState YES; sleep 22
  pid=$(pgrep -f "^$app/Contents/MacOS/" | head -1); echo "started $name pid $pid"; ./ax "$pid" state > /dev/null; sleep 2; [ "$ENGINE" = webkit ] && usewebkit; shot "started-$name"; }
usewebkit() { key 'keystroke "," using command down'; sleep 4; click Engines; ./ax "$pid" state | grep -iE "webkit|chromium|engine" | head -12; at=$(./ax "$pid" dump | grep -i "webkit" | head -4); echo "$at"; spot click 50 20; shot settings-webkit; key 'keystroke "w" using command down'; sleep 2; }
stop() { kill "$pid" 2>/dev/null; sleep 4; }
alive() { kill -0 "$pid" 2>/dev/null && echo "R   Crest is open" || echo "R   Crest has quit"; }
python3 -I "$here/site.py" & site=$!; sleep 1
. "$here/$PART.sh"
ls ~/Library/Logs/DiagnosticReports 2>/dev/null | grep -i crest | sed 's/^/R CRASH /'
kill $site; exit 0
