set -uo pipefail
here="$PWD/.space-check"; cd "$RUNNER_TEMP"; sw_vers -productVersion; ditto -x -k CrestSmoke.zip smoke; app="$PWD/smoke/CrestNativeCore.app"; xattr -cr "$app"
swiftc -o ax "$here/ax.swift" & swiftc -o pointer "$here/pointer.swift" & wait
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$app"
launch() { name=$1; [ -n "${pid:-}" ] && { kill "$pid"; sleep 2; }; rm -rf "$HOME/Library/Application Support/Crest/ControlPlane/Isolated"; defaults write "com.pauldavis.crest.isolated.sp-$name" crest.onboarding.completed -bool YES
  open -n --env CREST_ISOLATED_SESSION=1 --env CREST_ISOLATED_PERSISTENCE_ID="sp-$name" --env CREST_USE_IN_MEMORY_CREDENTIALS=1 --env CREST_SHOWCASE_SESSION=1 --env CREST_TEST_SPACES=$2 ${3:+--env CREST_TEST_FIXED=1} "$app" --args -ApplePersistenceIgnoreState YES ${ARGS:-}; sleep 12
  pid=$(pgrep -f "$app/Contents/MacOS/CrestNativeCore" | head -1); echo "=== $VERSION $name (pid $pid)"
  osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid)" -e 'set frontmost to true' -e 'set position of window 1 to {20, 40}' -e 'set size of window 1 to {1100, 700}' -e 'end tell'; sleep 2; well; }
well() { ./ax "$pid" dump > dump.txt; grep -E "space-switcher|space-picker|\|Spaces?\||Show (Next|Previous)" dump.txt | head -8; read -r wx wy < <(./ax "$pid" find space-switcher-picker | head -1); echo "well $wx $wy"; }
shot() { screencapture -x -R20,40,1100,700 "$1.png"; sips -s format jpeg -s formatOptions 60 -Z 1100 "$1.png" --out f.jpg >/dev/null; [ -n "${FULL:-}" ] && echo "SHOT $VERSION-$name-$1-full $(base64 -i f.jpg | tr -d '\n')"
  screencapture -x -R20,655,330,85 c.png; sips -s format jpeg -s formatOptions 85 c.png --out c.jpg >/dev/null; echo "SHOT $VERSION-$name-$1 $(base64 -i c.jpg | tr -d '\n')"; }
spaces() { grep -E "AXButton\|\|?(Work|Personal|Space [0-9]+)\|" dump.txt | tail -${1:-12}; }
pick() { at=$(./ax "$pid" find "$1" | tail -1); echo "pick $1 $at"; ./pointer click $at; sleep 2; ./pointer move 700 300; }
[ "$VERSION" = before ] && exit 0
strip() { screencapture -x -R60,690,215,52 c.png; sips -s format jpeg -s formatOptions 85 c.png --out c.jpg >/dev/null; echo "SHOT $VERSION-$name-$1 $(base64 -i c.jpg | tr -d '\n')"; }
cat > style.swift <<'S'
import AppKit
print("scroller style", NSScroller.preferredScrollerStyle == .legacy ? "always (legacy)" : "overlay")
S
swiftc -o style style.swift
PX=150; PY=700
for mode in Always WhenScrolling; do
  defaults write -g AppleShowScrollBars -string $mode; sleep 1; ./style
  launch "bars-$mode" 9 fixed; FULL=1 shot start; echo "scroll bars in the switcher: $(grep -A40 'space-switcher-picker' dump.txt | grep -c AXScrollBar), in the window: $(grep -c AXScrollBar dump.txt)"
  grep -B3 -A3 AXScrollBar dump.txt | head -30
  for k in 1 2 3 4 5 6; do ./pointer swipe $PX $PY -8 12 & sleep 0.15; strip "during$k"; wait $!; done
  sleep 2; strip after; ./pointer swipe $PX $PY 12 40; sleep 1; ./pointer tick $PX $PY -1 2 & sleep 0.2; strip tick; wait $!
done
# Carry a Space to another place while the lane is scrolled.
./pointer swipe $PX $PY 12 40; ./pointer swipe $PX $PY -8 12; sleep 1; ./ax "$pid" dump > dump.txt; spaces 9; strip lift-before
./pointer carry 230 716 110 716 & sleep 1.6; strip lifted; wait $!; sleep 2; strip lift-after; ./ax "$pid" dump > dump.txt; spaces 9
kill "$pid"; exit 0
