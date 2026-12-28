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
echo "== 1 a first launch loads what was loaded"
seed; launch; sleep 40; cat web.log; windows; rows
osascript -e 'tell application "System Events" to tell (first process whose unix id is '"$pid"') to set position of window 2 to {60, 60}'; sleep 1; shot two
echo "== 2 a crash while reopening asks"
kill -9 "$pid"; gone; launch; sleep 10; windows; shot asked; cat web.log
press "Don’t Reopen" || true; press "Don't Reopen"; sleep 12; echo "after Do not reopen:"; cat web.log; shot notreopened; rows
key 'keystroke "q" using command down'; gone
echo "== 3 a crash while reopening, then Reopen"
seed; launch; sleep 20; kill -9 "$pid"; gone; launch; sleep 8; press "Reopen"; sleep 15; cat web.log
echo "== 4 Settings, then off"
key 'keystroke "," using command down'; sleep 6; windows; shot settings 1500
osascript -e 'tell application "System Events" to tell (first process whose unix id is '"$pid"')' -e 'repeat with e in (entire contents of window 1)' -e 'try' -e 'if class of e is checkbox then log (name of e as text) & "|" & (description of e as text) & "|" & (value of e as text)' -e 'end try' -e 'end repeat' -e 'end tell' 2>&1 | head -30
osascript -e 'tell application "System Events" to tell (first process whose unix id is '"$pid"')' -e 'repeat with e in (entire contents of window 1)' -e 'try' -e 'if class of e is checkbox and ((name of e as text) contains "Reopen tabs" or (description of e as text) contains "Reopen tabs") then' -e 'click e' -e 'return "switched off"' -e 'end if' -e 'end try' -e 'end repeat' -e 'end tell' 2>&1 | tail -1
sleep 2; shot off 1500
key 'keystroke "q" using command down'; gone; launch; sleep 20; echo "with the setting off:"; cat web.log; shot offlaunch
key 'keystroke "q" using command down'; gone; ls ~/Library/Logs/DiagnosticReports 2>/dev/null | grep -i crest
cd "$GITHUB_WORKSPACE"; f=$(xcrun --find swift-format); "$f" lint --strict --configuration .swift-format $(cat "$here/swift-files") && echo "swift-format clean"
exit 0
