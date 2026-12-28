set -uo pipefail
here="$PWD/.reopen-check"; cd "$RUNNER_TEMP"; sw_vers; ditto -x -k CrestSmoke.zip smoke; app="$PWD/smoke/CrestNativeCore.app"; xattr -cr "$app"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$app"
: > web.log; python3 "$here/server.py" web.log & sleep 1
id=reopen; lib="$HOME/Library/Application Support/Crest/ControlPlane/Isolated/$(printf %s "$id" | shasum -a 256 | cut -d' ' -f1)"
seed() { rm -rf "$lib"; mkdir -p "$lib"; tar xJf "$here/seed.txz" -C "$lib"; }
launch() {
  : > web.log; defaults write "com.pauldavis.crest.isolated.$id" crest.onboarding.completed -bool YES
  open -n --env CREST_ISOLATED_SESSION=1 --env "CREST_ISOLATED_PERSISTENCE_ID=$id" --env CREST_USE_IN_MEMORY_CREDENTIALS=1 "$app" --args -ApplePersistenceIgnoreState YES
  pid=""; for _ in $(seq 100); do pid=$(pgrep -f "$app/Contents/MacOS/CrestNativeCore" | head -1); [[ -n "$pid" ]] && break; sleep 0.1; done; echo "launched as $pid"; }
shot() { screencapture -x -o "$1.png"; sips -Z ${2:-1100} -s format jpeg -s formatOptions 55 "$1.png" --out "$1.jpg" >/dev/null; echo "SHOT $1 $(base64 -i "$1.jpg" | tr -d '\n')"; }
rows() { sqlite3 "$lib/Library/device.sqlite" "select count(*) from device_loaded_tab; select reopening_pages from device_launch"; }
key() { osascript -e 'tell application "System Events" to tell (first process whose unix id is '"$pid"') to set frontmost to true' -e "tell application \"System Events\" to $1"; }
gone() { for _ in $(seq 150); do kill -0 "$pid" 2>/dev/null || { echo "quit"; return; }; sleep 0.1; done; echo "STILL RUNNING"; }
windows() { osascript -e 'tell application "System Events" to tell (first process whose unix id is '"$pid"') to get {name, position} of every window' 2>&1; }
press() { osascript -e 'tell application "System Events" to tell (first process whose unix id is '"$pid"')' -e 'repeat with w in windows' -e 'repeat with b in (buttons of w)' -e "if name of b is \"$1\" then" -e 'click b' -e 'return "pressed"' -e 'end if' -e 'end repeat' -e 'end repeat' -e 'end tell' 2>&1 | tail -1; }
swiftc -O -o pointer "$here/pointer.swift"
crop() { screencapture -x -R1360,170,380,190 "$1.png"; sips -s format jpeg -s formatOptions 85 "$1.png" --out "$1.jpg" >/dev/null; echo "SHOT $1 $(base64 -i "$1.jpg" | tr -d '\n')"; }
seed; launch; sleep 16; cat web.log; key 'keystroke "," using command down'; sleep 5; screencapture -x -R900,130,900,460 on.png; sips -s format jpeg -s formatOptions 80 on.png --out on.jpg >/dev/null; echo "SHOT on $(base64 -i on.jpg | tr -d '\n')"
./pointer click 1476 271; sleep 3; screencapture -x -R900,130,900,460 off.png; sips -s format jpeg -s formatOptions 80 off.png --out off.jpg >/dev/null; echo "SHOT off $(base64 -i off.jpg | tr -d '\n')"
key 'keystroke "q" using command down'; gone; launch; sleep 20; echo "with the setting off:"; cat web.log; shot offlaunch
key 'keystroke "q" using command down'; gone
cd "$GITHUB_WORKSPACE"; f=$(xcrun --find swift-format); "$f" lint --strict --configuration .swift-format $(cat "$here/swift-files") && echo "swift-format clean"
exit 0
