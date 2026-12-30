set -uo pipefail
here="$PWD/.menu-check"; cd "$RUNNER_TEMP"
gh release download "$TAG" --repo crest-browser/Crest --pattern 'Installer-*.dmg' --dir dmg || exit 1
swiftc -o ax "$here/ax.swift" & swiftc -o pointer "$here/pointer.swift" & wait
hdiutil attach -nobrowse -readonly -mountpoint "$PWD/mnt" dmg/*.dmg >/dev/null; mkdir copy; app="$PWD/copy/Crest.app"; ditto "$(ls -d mnt/*.app | head -1)" "$app"; hdiutil detach "$PWD/mnt" >/dev/null
echo "VERSION $(defaults read "$app/Contents/Info" CFBundleShortVersionString) $(defaults read "$app/Contents/Info" CFBundleIdentifier)"
fw="$(ls -d "$app/Contents/Frameworks/Chromium Framework.framework/Versions/"[0-9]* | head -1)"; bin="$fw/Chromium Framework"; ls -la "$bin"; shasum -a 256 "$bin"; id=$(defaults read "$app/Contents/Info" CFBundleIdentifier)
if [ -n "${ENGINE_RUN:-}" ]; then
  gh run download "$ENGINE_RUN" --repo crest-browser/Crest --name "$ENGINE_PART" --dir out || exit 1
  (cd out && shasum -a 256 -c SHA256SUMS) || exit 1
  mkdir new; cat out/part-* | zstd -q -d | tar -C new -xf - '*/Chromium.app/*'; rm -rf out
  new="$(find new -type f -name 'Chromium Framework' | grep '/Versions/[0-9]' | head -1)"; echo "NEW $new"; [ -n "$new" ] || exit 1
  [ "$(basename "$(dirname "$new")")" = "$(basename "$fw")" ] || { echo "ENGINE VERSION DIFFERS"; exit 1; }
  diff <(cd "$(dirname "$new")" && find . -type f | sort) <(cd "$fw" && find . -type f | sort) | head -20
  cp "$new" "$bin"; ls -la "$bin"; shasum -a 256 "$bin"
fi
grep -c "identity-credentials-get' feature is not enabled in this document" "$bin"; strings - -a "$bin" | grep -m3 -E "FedCmActiveMode$"
rm -f "$app/Contents/embedded.provisionprofile"
codesign --force --deep --sign - "$app" 2>&1 | tail -3; codesign --verify --deep "$app" && echo SIGNED
exe="$app/Contents/MacOS/"; name=signin; python3 "$here/site.py" & server=$!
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
own() { click_b() { at $((x + w*62/100)) $((y + h*$1/100)); sleep 4; wins "$2"; shot "$2"; }; click_b 40 own-fedcm; click_b 57 own-fedcm-open; key 'keystroke "w" using command down'; sleep 2; wins "after close"; click_b 22 own-open; key 'keystroke "w" using command down'; sleep 2; wins "after close"; }
site() { go "$2" 14; ./ax "$pid" state >/dev/null; sleep 3; local before after place; ./ax "$pid" dump | grep -i google | head -12
  place=$(./ax "$pid" dump | grep -iE "AX(Button|Link)[|].*google" | grep -oE "\([-0-9., ]+\)$" | tr -d '(),' | awk '$4>20' | tail -1); echo "google at $place"; shot "$1"; [ -z "$place" ] && { echo "RESULT $1 BUTTON NOT FOUND"; return; }
  before=$(wins "$1 before"); set -- $1 $place; at $(python3 -c "print($2+$4/2, $3+$5/2)"); sleep 10; after=$(wins "$1 after"); echo "$before"; echo "$after"; shot "$1-pressed"
  echo "$after" | grep -qiE "google" && { echo "RESULT $1 WINDOW OPENED"; key 'keystroke "w" using command down'; sleep 3; wins "$1 closed"; } || echo "RESULT $1 no Google window"; }
own
site employes "https://app.employes.nl/"
site pinterest "https://www.pinterest.com/login/"
site gsi-optin "http://localhost:8810/fed"
site gsi-default "http://localhost:8810/plain"
site notion "https://www.notion.so/login"
site figma "https://www.figma.com/login"
echo "ALIVE $(pgrep -f "$exe" | wc -l)"; ls ~/Library/Logs/DiagnosticReports 2>/dev/null; kill $server; exit 0
