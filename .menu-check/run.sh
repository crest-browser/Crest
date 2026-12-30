set -uo pipefail
here="$PWD/.menu-check"; cd "$RUNNER_TEMP"; sw_vers; swiftc -o pointer "$here/pointer.swift"
python3 "$here/site.py" & site=$!; sleep 1
shot() { screencapture -x "$1.png"; sips -Z 1300 -s format jpeg -s formatOptions 60 "$1.png" --out "$1.jpg" >/dev/null; echo "SHOT $(sw_vers -productVersion)-$1 $(base64 -i "$1.jpg" | tr -d '\n')"; }
key() { osascript -e 'tell application "Safari" to activate' -e "tell application \"System Events\" to $1"; }
site() { echo "$*" > /tmp/menu/site; sleep 1; }
open -a Safari http://127.0.0.1:8810/leave; sleep 12
for to in 127.0.0.1:8810/green localhost:8811/green; do n=${to%%:*}
  site "mark safari $n"; key 'keystroke "t" using command down'; sleep 2; key 'keystroke "http://127.0.0.1:8810/leave"'; key 'key code 36'; sleep 5
  ./pointer click 1000 330; sleep 1; key 'keystroke "ab"'; sleep 1; shot "safari-typed-$n"
  site "leave safari $n"; key 'keystroke "l" using command down'; sleep 1; key "keystroke \"http://$to\""; key 'key code 36'; sleep 5; shot "safari-after-$n"; key 'key code 53'; sleep 2
done
kill $site; exit 0
