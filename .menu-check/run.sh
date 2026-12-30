set -uo pipefail
here="$PWD/.menu-check"; cd "$RUNNER_TEMP"; sw_vers; defaults read /Applications/Safari.app/Contents/Info CFBundleShortVersionString
swiftc -swift-version 5 -o probe "$here/probe.swift" 2>&1 | grep error; swiftc -o pointer "$here/pointer.swift"
python3 "$here/site.py" & site=$!; sleep 1
./probe 2>/dev/null & p=$!; for i in $(seq 150); do kill -0 $p 2>/dev/null || break; sleep 1; done; kill $p 2>/dev/null
shot() { screencapture -x "$1.png"; sips -Z 1300 -s format jpeg -s formatOptions 60 "$1.png" --out "$1.jpg" >/dev/null; echo "SHOT $(sw_vers -productVersion)-$1 $(base64 -i "$1.jpg" | tr -d '\n')"; }
key() { osascript -e 'tell application "Safari" to activate' -e "tell application \"System Events\" to $1"; }
osascript -e 'tell application "System Events" to get name of first process' || true
open -a Safari http://127.0.0.1:8810/leave; sleep 12
osascript -e 'tell application "Safari" to activate' -e 'tell application "Safari" to set bounds of front window to {100, 60, 1300, 800}'; sleep 2; shot safari-start
for to in 127.0.0.1:8810/green localhost:8811/green; do
  echo "SAFARI to $to"; key 'keystroke "l" using command down'; sleep 1; key 'keystroke "127.0.0.1:8810/leave?'$RANDOM'"'; key 'key code 36'; sleep 4
  for y in 140 160 180; do ./pointer click 300 $y; done; sleep 1; key 'keystroke "ab"'; sleep 1; shot "safari-typed-${to%%:*}"
  echo "SAFARI goes"; key 'keystroke "l" using command down'; sleep 1; key "keystroke \"$to\""; key 'key code 36'; sleep 5; shot "safari-after-${to%%:*}"; echo "SAFARI done"
  key 'key code 36'; sleep 3
done
kill $site; exit 0
