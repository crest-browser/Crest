set -uo pipefail
here="$PWD/.menu-check"; cd "$RUNNER_TEMP"
gh release download "$TAG" --repo crest-browser/Crest --pattern 'Installer-*.dmg' --dir dmg || exit 1
swiftc -o ax "$here/ax.swift" & swiftc -o pointer "$here/pointer.swift" & wait
hdiutil attach -nobrowse -readonly -mountpoint "$PWD/mnt" dmg/*.dmg >/dev/null; mkdir copy; app="$PWD/copy/Crest.app"; ditto "$(ls -d mnt/*.app | head -1)" "$app"; hdiutil detach "$PWD/mnt" >/dev/null
echo "VERSION $(defaults read "$app/Contents/Info" CFBundleShortVersionString) $(defaults read "$app/Contents/Info" CFBundleIdentifier)"
exe="$app/Contents/MacOS/"; name=signin; python3 "$here/site.py" & site=$!
defaults write "com.pauldavis.crest.isolated.$name" crest.onboarding.completed -bool YES
open -n --env CREST_ISOLATED_SESSION=1 --env CREST_ISOLATED_PERSISTENCE_ID=$name --env CREST_USE_IN_MEMORY_CREDENTIALS=1 "$app" --args -ApplePersistenceIgnoreState YES; sleep 18
pid=$(pgrep -f "$exe" | head -1); echo "pid $pid"
shot() { screencapture -x "$1.png"; sips -Z 1300 -s format jpeg -s formatOptions 55 "$1.png" --out "$1.jpg" >/dev/null; echo "SHOT $V-$1 $(base64 -i "$1.jpg" | tr -d '\n')"; }
key() { osascript -e 'tell application "System Events" to tell (first process whose unix id is '"$pid"') to set frontmost to true' -e "tell application \"System Events\" to $1"; }
wins() { echo "WINDOWS $1: $(osascript -e 'tell application "System Events" to tell (first process whose unix id is '"$pid"') to get {name, position, size} of windows' 2>&1)"; }
at() { ./pointer click $1 $2; sleep 1; }
go() { key 'keystroke "l" using command down'; sleep 1; key "keystroke \"$1\""; sleep 1; key 'key code 36'; sleep $2; }
frame() { osascript -e 'tell application "System Events" to tell (first process whose unix id is '"$pid"') to get {position, size} of window 1' | tr -d ','; }
find_google() { ./ax "$pid" dump | grep -iE "google|AXWebArea" | head -20; }
key 'keystroke "t" using command down'; sleep 2; key 'keystroke "http://127.0.0.1:8810/"'; key 'key code 36'; sleep 6
read -r x y w h <<< "$(frame)"; echo "window $x $y $w $h"; shot own-loaded
own() { click_b() { at $((x + w*62/100)) $((y + h*$1/100)); sleep 4; wins "$2"; shot "$2"; }; click_b 40 "$1-own-fedcm"; click_b 57 "$1-own-fedcm-open"; key 'keystroke "w" using command down'; sleep 2; wins "$1 after close"; click_b 22 "$1-own-open"; key 'keystroke "w" using command down'; sleep 2; wins "$1 after close"; }
employes() { go "https://app.employes.nl/" 14; ./ax "$pid" state >/dev/null; sleep 2; find_google; shot "$1-site"; wins "$1 site before"
  place=$(./ax "$pid" dump | grep -iE "AXButton.*google|AXLink.*google" | grep -oE "\([-0-9., ]+\)$" | tail -1 | tr -d '(),'); echo "google at $place"; [ -z "$place" ] && return
  set -- $1 $place; at $(python3 -c "print($2+$4/2, $3+$5/2)"); sleep 9; wins "$1 site after"; shot "$1-site-pressed"; }
press() { ./ax "$pid" press "$1"; sleep 6; }
osascript -e 'tell application "System Events" to tell (first process whose unix id is '"$pid"') to get name of menu items of menu 1 of menu bar item "Page" of menu bar 1'
press "Page > Open Page in WebKit"; shot webkit-own
own_wk() { at $((x + w*62/100)) $((y + h*22/100)); sleep 4; wins webkit-own-open; shot webkit-own-open; key 'keystroke "w" using command down'; sleep 2; }
own_wk
go "https://app.employes.nl/" 14; press "Page > Open Page in WebKit"; sleep 8
./ax "$pid" state >/dev/null; sleep 2; find_google; shot webkit-site
place=$(./ax "$pid" dump | grep -iE "AXButton.*google|AXLink.*google" | grep -oE "\([-0-9., ]+\)$" | tail -1 | tr -d '(),'); echo "google at $place"
[ -n "$place" ] && { set -- $place; at $(python3 -c "print($1+$3/2, $2+$4/2)"); sleep 9; wins "webkit site after"; shot webkit-site-pressed; }
kill $site; exit 0
