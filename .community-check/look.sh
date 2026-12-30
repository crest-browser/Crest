set -uo pipefail
here="$PWD/.community-check"; cd "$RUNNER_TEMP"; mkdir -p smoke out; ditto -x -k CrestChromium.zip smoke; app="$PWD/smoke/Crest Check.app"; xattr -cr "$app"; sw_vers | tail -2
for t in ax pointer rec keys; do swiftc -O -o $t "$here/$t.swift" || exit 1; done
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$app"
python3 "$here/server.py" > web.log 2>&1 & sleep 1; curl -s localhost:8810/red | head -c 60; echo; ./pointer windows | tail -2
X=60; Y=60; WW=1200; HH=760
se() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid)" -e "$1" -e 'end tell' 2>&1 | tail -1; }
key() { se 'set frontmost to true' >/dev/null; osascript -e "tell application \"System Events\" to $1"; }
launch() { name=$1; [ -n "${pid:-}" ] && { kill "$pid"; sleep 4; }; defaults write "com.pauldavis.crest.isolated.pr-$name" crest.onboarding.completed -bool YES
  open -n --env CREST_ISOLATED_SESSION=1 --env CREST_ISOLATED_PERSISTENCE_ID="pr-$name" --env CREST_USE_IN_MEMORY_CREDENTIALS=1 "$app" --args --crest-control-plane "--user-data-dir=$PWD/profile-$name" --no-first-run --no-default-browser-check --use-mock-keychain -ApplePersistenceIgnoreState YES ${EXTRA:-}; sleep 20
  pid=$(pgrep -f "$app/Contents/MacOS/" | head -1); se 'set frontmost to true'; se "set position of window 1 to {$X, $Y}"; se "set size of window 1 to {$WW, $HH}"; sleep 2
  win=$(./pointer windows | awk -v p=$pid '$2==p' | grep ' 0 {' | head -1 | awk '{print $1}'); echo "=== $VERSION $name pid $pid window $win"; }
page() { key 'keystroke "t" using command down'; sleep 2; key "keystroke \"127.0.0.1:8810/$1\""; sleep 0.5; key 'key code 36'; sleep 6; ./ax "$pid" state >/dev/null; sleep 1; }
shot() { screencapture -x -R$X,$Y,$WW,$HH "out/$1.png"; }
click() { at=$(./ax "$pid" find "$1" | sed -n "${2:-1}p"); [ -z "$at" ] && { echo "MISSING $1"; return 1; }; ./pointer click $at; }
record() { ./rec "$win" "$PWD/out/$1.mov" "$2" & recorder=$!; sleep 1.5; }
. "$here/steps-$STEPS.sh"
