# Editing the address in place, with real keys and clicks, in the published app. Ends green when it could look.
set -uo pipefail
here="$PWD/.click-check"; cd "$RUNNER_TEMP"; sw_vers | tail -2
gh release download "$TAG" --dir dl --pattern 'Installer-*.dmg' || exit 1; mkdir -p mnt; hdiutil attach -nobrowse -readonly -quiet -mountpoint mnt dl/Installer-*.dmg; ditto mnt/Crest.app Crest.app; hdiutil detach -quiet mnt; app="$PWD/Crest.app"
echo "APP $(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist") build $(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$app/Contents/Info.plist")"
swiftc -o ax "$here/ax.swift"; swiftc -o pointer "$here/pointer.swift"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$app"
X=40; Y=40; W=1360; H=860; id=address; defaults write "com.pauldavis.crest.isolated.$id" crest.onboarding.completed -bool YES
se() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid)" -e "$1" -e 'end tell' 2>&1 | tail -1; }
key() { osascript -e "tell application \"System Events\" to $1"; sleep "${2:-0.7}"; }
type() { key "keystroke \"$1\"" "${2:-1}"; }
shot() { screencapture -x -R$X,$Y,$W,$H "$1.png"; sips -Z 1300 -s format jpeg -s formatOptions 60 "$1.png" --out "$1.jpg" >/dev/null; echo "SHOT $1 $(base64 -i "$1.jpg" | tr -d '\n')"; }
layout() { se "click menu item \"$1\" of menu 1 of menu item \"Layout\" of menu \"View\" of menu bar 1"; sleep 2; }
said() { sleep 0.6; tr '\n' ';' < web.log; : > web.log; }
focus() { ./ax "$pid" focus; }
title() { se 'get name of first window whose subrole is "AXStandardWindow"'; }
open_() { key 'keystroke "l" using command down' 1; }
enter() { key 'key code 36' 3; }
esc() { key 'key code 53'; }
go() { key 'keystroke "t" using command down' 1.5; type "127.0.0.1:8123/p$1"; enter; }
pass=0; bad=0
want() { case "$3" in *"$2"*) echo "  ok   $1 | $3"; pass=$((pass+1)) ;; *) echo "  FAIL $1 | wanted: $2 | $3"; bad=$((bad+1)) ;; esac; }
away() { esc; esc; esc; ./pointer click $blank; sleep 0.5; : > web.log; }
: > web.log; python3 "$here/server.py" web.log & server=$!; sleep 1
open -n --env CREST_ISOLATED_SESSION=1 --env "CREST_ISOLATED_PERSISTENCE_ID=$id" --env CREST_USE_IN_MEMORY_CREDENTIALS=1 "$app" --args -ApplePersistenceIgnoreState YES; sleep 16
pid=$(pgrep -f "^$app/Contents/MacOS/" | head -1); echo "launched $pid"
se 'set frontmost to true'; se "set position of window 1 to {$X, $Y}"; se "set size of window 1 to {$W, $H}"; sleep 1
go 1; go 2; layout "Top Bar"; ./ax "$pid" state | grep -iE "address|text:" ; sleep 1; ./ax "$pid" state >/dev/null
box=$(./ax "$pid" find "Write here" | head -1); link=$(./ax "$pid" find "Follow here" | head -1); blank="${box%% *} $(echo "${link##* } + 80" | bc)"; echo "PLACES box $box link $link blank $blank"
round() { echo "=== $1"; away
  open_; open_; want "$1: Command-L twice keeps it open and selects all" "8123/p2 | at" "$(focus)"; type "127.0.0.1:8123/p3"; enter; want "$1: typing after Command-L twice lands there" "Page 3" "$(title)"; open_; type "127.0.0.1:8123/p2"; enter; away
  open_; f=$(focus); want "$1: Command-L selects the whole address" "8123/p2 | at" "$f"; shot "$2-1-open"
  field="$(echo "$f" | sed -E 's/.* at (-?[0-9]+) (-?[0-9]+) ([0-9]+) ([0-9]+)$/\1 \2 \3 \4/' | awk '{print $1+$3/2, $2+$4/2}')"; echo "  field at $field"
  type exam; want "$1: typing replaces it" "value: exam" "$(focus)"; shot "$2-2-typed"
  esc; want "$1: first Escape brings the address back" "8123/p2" "$(focus)"
  esc; type z 0.5; want "$1: after the second Escape, keys reach the page" "key outside z" "$(said)"; away
  open_; type "127.0.0.1:8123/p3"; enter; want "$1: Return opens the typed address" "Page 3" "$(title)"
  open_; type "8123/p1"; shot "$2-3-suggestions"; key 'key code 125'; echo "  after Down: $(focus)"; enter; echo "  Down and Return opened: $(title)"
  open_; type "127.0.0.1:8123/p2"; enter; want "$1: back on Page 2" "Page 2" "$(title)"
  open_; printf nothing | pbcopy; key 'keystroke "c" using command down'; want "$1: Command-C copies the address" "8123/p2" "$(pbpaste)"
  printf '127.0.0.1:8123/p3' | pbcopy; key 'keystroke "v" using command down'; want "$1: Command-V pastes" "8123/p3" "$(focus)"; enter; want "$1: the pasted address opens" "Page 3" "$(title)"
  open_; type "127.0.0.1:8123/p2"; enter; away
  ./pointer click $field; sleep 1; want "$1: a click on the address selects it all" "8123/p2 | at" "$(focus)"; ./pointer click $field; sleep 0.7; want "$1: a second click sets the caret" "selected:  |" "$(focus)"; away
  open_; type "half typed"; key 'keystroke tab using control down' 1.5; echo "  Control-Tab with text typed: $(title) | $(focus)"; shot "$2-4-other-tab"; key 'keystroke tab using control down' 1.5; echo "  and back: $(title) | $(focus)"; away
  for how in cmdclick middle; do n=$(./ax "$pid" state | grep -c "Page 2"); open_; : > web.log; ./pointer $how $link; sleep 2; echo "  $how on the link with the address open: $(said) | $(title) | rows named Page 2: $n, then $(./ax "$pid" state | grep -c "Page 2")"; away; done; }
back() { for n in 1 2 3 4 5 6; do case "$(title)" in *"Page 2"*) return;; esac; key 'keystroke tab using control down' 1.5; done; echo "  Page 2 isn't in front: $(title)"; }
round "top bar" top
for n in 1 2 3; do layout "Icons"; layout "Top Bar"; back; away; open_; echo "  Command-L after Icons, then Top Bar: $(focus)"; [ $n = 1 ] && shot after-layout; done; away
echo "=== other layouts"; se 'get name of menu items of menu 1 of menu item "Layout" of menu "View" of menu bar 1'
for l in "Sidebar" "Icons"; do layout "$l"; back; away; open_; echo "  $l: $(focus)"; shot "layout-$l"; type "127.0.0.1:8123/p3"; enter; want "$l: Return opens the typed address" "Page 3" "$(title)"; open_; type "127.0.0.1:8123/p2"; enter; done
layout "Top Bar"; back; W=620; se "set size of window 1 to {$W, $H}"; sleep 1; away; open_; echo "  narrow window: $(focus)"; type exam; shot narrow; away
W=1360; se "set size of window 1 to {$W, $H}"; sleep 1; key 'keystroke "f" using {control down, command down}' 4; echo "  full screen: $(se 'get value of attribute "AXFullScreen" of window 1')"
open_; want "full screen: Command-L selects the whole address" "8123/p2 | at" "$(focus)"; type "127.0.0.1:8123/p3"; shot full-screen; enter; want "full screen: Return opens" "Page 3" "$(title)"
key 'keystroke "f" using {control down, command down}' 4
echo "RESULT $pass ok, $bad failed"; ls "$HOME/Library/Logs/DiagnosticReports" 2>/dev/null | grep -i crest | sed 's/^/CRASH /'
kill $server $pid; exit 0
