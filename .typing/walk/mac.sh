set -uo pipefail
here="$PWD/.typing/walk"; cd "$RUNNER_TEMP"; ditto -x -k CrestChromium.zip smoke; app="$PWD/smoke/Crest Check.app"; swiftc -o typekeys "$here/../typekeys.swift"; xattr -cr "$app"
swiftc -o ax "$here/ax.swift" 2>/dev/null
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$app"
defaults write com.pauldavis.crest.isolated.cmd crest.onboarding.completed -bool YES
open -n --stderr "$PWD/stderr.txt" --env CREST_ISOLATED_SESSION=1 --env CREST_ISOLATED_PERSISTENCE_ID=cmd --env CREST_USE_IN_MEMORY_CREDENTIALS=1 "$app" --args "--user-data-dir=$PWD/profile" --no-first-run --use-mock-keychain --crest-control-plane -ApplePersistenceIgnoreState YES
sleep 18; pid=$(pgrep -f "^$app/Contents/MacOS/" | head -1); echo "pid $pid"; ./ax "$pid" trusted
se() { osascript -e "tell application \"System Events\" to $1" 2>&1 | grep -v '^$' | head -2; }
front() { osascript -e 'tell application "System Events" to set frontmost of (first process whose unix id is '"$pid"') to true' >/dev/null 2>&1; }
shot() { screencapture -x s.png; sips -Z 1100 -s format jpeg -s formatOptions 50 s.png --out s.jpg >/dev/null; echo "SHOT $VERSION-$1 $(base64 -i s.jpg | tr -d '\n')"; }
./ax "$pid" state | sort > was
n=0
seen() { n=$((n+1)); kill -0 "$pid" 2>/dev/null || { echo "CRASHED at $1"; cat stderr.txt | tail -20; exit 1; }
  ./ax "$pid" state | sort > now; echo "STEP $n $1"; echo "   $(grep -c ^WINDOW now) windows; $(grep ^PAGE now | tr '\n' ' ')"; diff was now | grep '^[<>]' | cut -c1-150 | head -9; cp now was; }
key() { front; se "$2"; sleep "${3:-2}"; seen "$1"; }
pick() { front; osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to click menu item \"$2\" of menu 1 of menu bar item \"$1\" of menu bar 1" 2>&1 | grep -i error; sleep "${3:-2}"; seen "MENU $1 > $2"; }
go() { front; se 'keystroke "'"$1"'" using command down' >/dev/null; sleep 1; se "keystroke \"$2\""; sleep 1; se 'key code 36'; sleep 5; seen "$3"; }
menus() { front; ./ax "$pid" menubar > "menu-$1"; sed "s/^/MENUBAR $1 /" "menu-$1"; }
clip() { echo "   clipboard: $(pbpaste | head -c 200)"; }
letters() { front; ./typekeys 25 60; sleep 1; }
. "$here/steps.sh"
grep -v "^$" stderr.txt | tail -15 | sed 's/^/STDERR /'
kill "$pid"; exit 0
