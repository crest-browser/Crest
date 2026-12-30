set -uo pipefail
SHOWCASE=1
here="$PWD/.menu-check"; cd "$RUNNER_TEMP"; ditto -x -k CrestSmoke.zip smoke; app="$PWD/smoke/CrestNativeCore.app"; xattr -cr "$app"
swiftc -o ax "$here/ax.swift"; swiftc -o pointer "$here/pointer.swift"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$app"
launch() { name=$1; [ -n "${pid:-}" ] && { kill "$pid"; sleep 3; }; [ -n "${KEEP:-}" ] || rm -rf "$HOME/Library/Application Support/Crest/ControlPlane/Isolated"; defaults write "com.pauldavis.crest.isolated.menu-$name" crest.onboarding.completed -bool YES
  open -n --env CREST_ISOLATED_SESSION=1 --env CREST_ISOLATED_PERSISTENCE_ID="menu-$name" --env CREST_USE_IN_MEMORY_CREDENTIALS=1 ${SHOWCASE:+--env CREST_SHOWCASE_SESSION=1} ${EXTRA:+--env "$EXTRA"} "$app" --args -ApplePersistenceIgnoreState YES; sleep 14
  pid=$(pgrep -f "$app/Contents/MacOS/CrestNativeCore" | head -1); echo "=== $VERSION mac $name (pid $pid)"; }
state() { echo "STATE $VERSION mac $name $1"; ./ax "$pid" state; }
menu() { echo "MENU $VERSION mac $name $1"; ./ax "$pid" menu; }
row() { at=$(./ax "$pid" item "$1" | head -1); [ -z "$at" ] && { echo "MISSING row $1"; return; }; ./pointer click $at; sleep 2; }
shot() { screencapture -x "$1.png"; sips -Z 1300 -s format jpeg -s formatOptions 60 "$1.png" --out "$1.jpg" >/dev/null; echo "SHOT $VERSION-mac-$1 $(base64 -i "$1.jpg" | tr -d '\n')"; }
click() { at=; for try in 1 2 3 4; do at=$(./ax "$pid" find "$1" | sed -n "${2:-1}p"); [ -n "$at" ] && break; sleep 2; done; [ -z "$at" ] && { echo "MISSING $1"; return; }; ./pointer click $at; sleep 2; }
key() { osascript -e 'tell application "System Events" to tell (first process whose unix id is '"$pid"') to set frontmost to true' -e "tell application \"System Events\" to $1"; }
python3 "$here/site.py" & site=$!; sleep 1
. "$here/steps-mac.sh"
kill $site
exit 0
