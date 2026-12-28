set -uo pipefail
here="$PWD/.menu-check"; cd "$RUNNER_TEMP"; ditto -x -k CrestSmoke.zip smoke; app="$PWD/smoke/CrestNativeCore.app"; xattr -cr "$app"
swiftc -o ax "$here/ax.swift"; swiftc -o pointer "$here/pointer.swift"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$app"
launch() { rm -rf "$HOME/Library/Application Support/Crest/ControlPlane/Isolated"; defaults write com.pauldavis.crest.isolated.menu crest.onboarding.completed -bool YES
  open -n --env CREST_ISOLATED_SESSION=1 --env CREST_ISOLATED_PERSISTENCE_ID=menu --env CREST_USE_IN_MEMORY_CREDENTIALS=1 --env CREST_SHOWCASE_SESSION=1 "$app" --args -ApplePersistenceIgnoreState YES; sleep 14
  pid=$(pgrep -f "$app/Contents/MacOS/CrestNativeCore" | head -1); echo "pid $pid"; }
shot() { screencapture -x "$1.png"; sips -Z 1300 -s format jpeg -s formatOptions 60 "$1.png" --out "$1.jpg" >/dev/null; echo "SHOT $VERSION-mac-$1 $(base64 -i "$1.jpg" | tr -d '\n')"; }
click() { at=$(./ax "$pid" find "$1" | sed -n "${2:-1}p"); [ -z "$at" ] && { echo "MISSING $1"; return; }; ./pointer click $at; sleep 2; }
key() { osascript -e 'tell application "System Events" to tell (first process whose unix id is '"$pid"') to set frontmost to true' -e "tell application \"System Events\" to $1"; }
. "$here/steps-mac.sh"
exit 0
