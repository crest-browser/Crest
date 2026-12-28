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
echo "== 1 a launch loads what was loaded, never the locked Space's tab"
seed; echo "rows before:"; rows; launch; sleep 25; cat web.log; shot launch1; echo "rows:"; rows
echo "== 2 Command-Q and again"
key 'keystroke "q" using command down'; gone; echo "rows after quitting:"; rows; launch; sleep 22; cat web.log; shot launch2
echo "== 3 a crash once settled reopens too"
sleep 45; echo "rows:"; rows; kill -9 "$pid"; gone; launch; sleep 20; cat web.log
echo "== 4 a crash while reopening asks"
kill -9 "$pid"; gone; launch; sleep 8; shot asked; cat web.log; key 'key code 53'; sleep 12; echo "after Escape or Don't Reopen:"; cat web.log; shot notreopened; rows
key 'keystroke "q" using command down'; gone
echo "== 5 Settings"
seed; launch; sleep 15; key 'keystroke "," using command down'; sleep 5; shot settings 1500
key 'keystroke "q" using command down'; gone; ls ~/Library/Logs/DiagnosticReports 2>/dev/null | grep -i crest
