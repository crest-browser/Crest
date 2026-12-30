set -uo pipefail
here="$PWD/.place-check"; cd "$RUNNER_TEMP"; mkdir -p smoke out
if [ "$VERSION" = stable ]; then
  hdiutil attach -quiet -nobrowse -mountpoint "$PWD/dmg" stable.dmg || exit 1; ditto dmg/Crest.app "smoke/Crest.app"; hdiutil detach -quiet dmg
else ditto -x -k CrestSmoke.zip smoke; fi
app="$(ls -d "$PWD"/smoke/*.app | head -1)"; xattr -cr "$app"; sw_vers | tail -2; echo "$app"
for t in ax ocr pointer; do swiftc -O -o $t "$here/$t.swift" || exit 1; done
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$app"
python3 "$here/server.py" > web.log 2>&1 &
id="$(defaults read "$app/Contents/Info" CFBundleIdentifier)"; X=40; Y=40; WW=1360; HH=860; bad=0
defaults write com.pauldavis.crest.isolated.place crest.onboarding.completed -bool YES
open -n --env CREST_ISOLATED_SESSION=1 --env CREST_ISOLATED_PERSISTENCE_ID=place --env CREST_USE_IN_MEMORY_CREDENTIALS=1 "$app" --args --crest-control-plane "--user-data-dir=$PWD/profile" --no-first-run --no-default-browser-check --use-mock-keychain -ApplePersistenceIgnoreState YES; sleep 20
pid=$(pgrep -f "$app/Contents/MacOS/" | head -1); echo "=== $VERSION pid $pid id $id"
se() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid)" -e "$1" -e 'end tell' 2>&1 | tail -1; }
key() { se 'set frontmost to true' >/dev/null; osascript -e "tell application \"System Events\" to $1"; }
pic() { screencapture -x -R$X,$Y,$WW,$HH "out/$1.png"; sips -s format jpeg -s formatOptions 45 -Z ${2:-620} "out/$1.png" --out "out/$1.jpg" >/dev/null 2>&1; echo "PICTURE $1 $(base64 -i "out/$1.jpg" | tr -d '\n')"; }
click() { at=$(./ax "$pid" find "$1" | head -1); [ -z "$at" ] && { echo "MISSING $1"; return 1; }; ./pointer click $at; }
ocrtap() { screencapture -x now.png; f=$(./ocr now.png "$1"); [ -z "$f" ] && { echo "MISSING $1"; return 1; }; set -- $f; b=$(osascript -e 'tell application "Finder" to get bounds of window of desktop' | tr -d ,); set -- $1 $2 $b; ./pointer click $(awk -v x=$1 -v y=$2 -v w=$5 -v h=$6 'BEGIN{printf "%d %d", x*w, y*h}'); sleep 1.5; }
layout() { se "click menu item \"$1\" of menu 1 of menu item \"Layout\" of menu \"View\" of menu bar 1" >/dev/null; sleep 2.5; }
notes() { [ -f /tmp/field-notes.log ] && { tail -n +$((seen + 1)) /tmp/field-notes.log | cut -c7-200 | tail -${1:-30}; seen=$(wc -l < /tmp/field-notes.log); }; true; }
seen=0
ask() { # ask <name> <top|bottom>: where Open Location types
  key 'keystroke "l" using command down'; sleep 1.2; ./ax "$pid" state > state.txt; f=$(./ax "$pid" dump | grep "AXTextField" | grep -v "Developer" | tail -4 | sed 's/^ *//' | tr '\n' ' ')
  y=$(./ax "$pid" focus); echo "ASK $1: focused field $y | $f"
  yy=${y##* }; yy=${yy%.*}; case "$2" in top) [ -n "$yy" ] && [ "$yy" -lt 110 ] && r=OK || r=WRONG ;; bottom) [ -n "$yy" ] && [ "$yy" -gt 780 ] && r=OK || r=WRONG ;; esac; echo "RESULT $1 $r"; [ $r = OK ] || bad=$((bad+1))
  pic "$1"; key 'key code 53'; sleep 0.5; key 'key code 53'; sleep 0.8; }
se 'set frontmost to true'; se "set position of window 1 to {$X, $Y}"; se "set size of window 1 to {$WW, $HH}"; sleep 2
osascript -e 'tell application "System Events" to keystroke "t" using command down'; sleep 2; key 'keystroke "127.0.0.1:8810/red"'; sleep 0.5; key 'key code 36'; sleep 6
layout "Top Bar"; ask top-first top
layout "Bottom Bar"; layout "Top Bar"; ask top-after-plain top
notes 12 > /dev/null
edit() { key 'keystroke "," using command down'; sleep 4; ./ax "$pid" state >/dev/null; click settings-layout; sleep 4; ocrtap "Bottom Bar"; sleep 1; ./pointer hold 180 114 700 878; [ "$1" = 1 ] && pic edit-held; ./pointer release 700 878; sleep 2; [ "$1" = 1 ] && pic edit-dropped; ocrtap "Done"; sleep 2; key 'keystroke "w" using command down'; sleep 2; se 'set frontmost to true'; }
edit 1; ask bottom-custom bottom; echo "--- notes of the editor"; notes 40
for n in 1 2 3; do
  layout "Top Bar"; echo "--- notes of going back to Top Bar $n"; notes 60; ask "top-back-$n" top; notes 1 >/dev/null
  [ $n = 3 ] || { edit 2; ask "bottom-custom-$n" bottom; notes 1 > /dev/null; }
done
layout "Bottom Bar"; layout "Top Bar"; ask top-after-plain-again top; layout "Icons"; layout "Top Bar"; ask top-after-icons top; echo "--- notes of the end"; notes 60
ls "$HOME/Library/Logs/DiagnosticReports" 2>/dev/null | grep -i crest; kill $pid; [ $bad = 0 ] && echo "ALL PASS $VERSION" || echo "FAIL $VERSION: $bad wrong"
