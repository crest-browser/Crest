set -uo pipefail
here="$PWD/.stable-check"; cd "$RUNNER_TEMP"
gh release download "$TAG" --dir dl --pattern 'Installer-*.dmg' || exit 1
mkdir -p mnt; hdiutil attach -nobrowse -readonly -quiet -mountpoint mnt dl/Installer-*.dmg; ditto mnt/Crest.app Crest.app; hdiutil detach -quiet mnt; app="$PWD/Crest.app"
echo "APP $VERSION $(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist") build $(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$app/Contents/Info.plist")"
swiftc -o ax "$here/ax.swift"; swiftc -o pointer "$here/pointer.swift"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$app"
main() { pgrep -f "^$app/Contents/MacOS/" | head -1; }
launch() { name=$1; [ -n "${pid:-}" ] && { kill "$pid"; sleep 3; }; [ -n "${KEEP:-}" ] || rm -rf "$HOME/Library/Application Support/Crest/ControlPlane/Isolated"; defaults write "com.pauldavis.crest.isolated.menu-$name" crest.onboarding.completed -bool YES
  open -n --env CREST_ISOLATED_SESSION=1 --env CREST_ISOLATED_PERSISTENCE_ID="menu-$name" --env CREST_USE_IN_MEMORY_CREDENTIALS=1 ${SHOWCASE:+--env CREST_SHOWCASE_SESSION=1} ${EXTRA:+--env "$EXTRA"} "$app" --args -ApplePersistenceIgnoreState YES; sleep 14
  pid=$(main); echo "=== $VERSION mac $name (pid $pid)"; }
state() { echo "STATE $VERSION mac $name $1"; ./ax "$pid" state; }
menu() { echo "MENU $VERSION mac $name $1"; ./ax "$pid" menu; }
row() { at=$(./ax "$pid" item "$1" | head -1); [ -z "$at" ] && { echo "MISSING row $1"; return; }; ./pointer click $at; sleep 2; }
shot() { screencapture -x "$1.png"; sips -Z 1300 -s format jpeg -s formatOptions 60 "$1.png" --out "$1.jpg" >/dev/null; echo "SHOT $VERSION-mac-$1 $(base64 -i "$1.jpg" | tr -d '\n')"; }
click() { at=$(./ax "$pid" find "$1" | sed -n "${2:-1}p"); [ -z "$at" ] && { echo "MISSING $1"; return; }; ./pointer click $at; sleep 2; }
key() { osascript -e 'tell application "System Events" to tell (first process whose unix id is '"$pid"') to set frontmost to true' -e "tell application \"System Events\" to $1"; }
. "$here/steps-mac.sh"
exit 0
