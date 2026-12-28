set -uo pipefail
here="$PWD/.parity"; cd "$RUNNER_TEMP"; sw_vers; ditto -x -k CrestSmoke.zip apps; app="$PWD/apps/CrestNativeCore.app"; defaults write com.pauldavis.crest.isolated.smoke crest.onboarding.completed -bool YES; xattr -cr "$app"
swiftc -O -o pointer "$here/pointer.swift"; export PATH="$PWD:$PATH"
exe="$app/Contents/MacOS/$(defaults read "$app/Contents/Info" CFBundleExecutable)"
CREST_ISOLATED_SESSION=1 CREST_USE_IN_MEMORY_CREDENTIALS=1 CREST_DESKTOP_COMPARISON=1 "$exe" -ApplePersistenceIgnoreState YES >native.log 2>&1 &
pid=$!; sleep 18; tail -5 native.log
P="first process whose unix id is $pid"
se() { osascript -e "tell application \"System Events\" to tell ($P)" -e "$1" -e 'end tell' 2>&1 | tail -1; }
key() { osascript -e "tell application \"System Events\" to $1"; sleep 0.8; }
W=1360; H=860; X=40; Y=40
shot() { screencapture -x -R$X,$Y,$W,$H "$1.png"; sips -s format jpeg -s formatOptions ${Q:-72} "$1.png" --out "$1.jpg" >/dev/null; echo "SHOT m$MAC-$1 $(base64 -i "$1.jpg" | tr -d '\n')"; }
full() { screencapture -x "$1.png"; sips -s format jpeg -s formatOptions 60 "$1.png" --out "$1.jpg" >/dev/null; echo "SHOT m$MAC-$1 $(base64 -i "$1.jpg" | tr -d '\n')"; }
at() { pointer click $((X+$1)) $((Y+$2)); sleep ${3:-1}; }
over() { pointer move $((X+$1)) $((Y+$2)); sleep 0.8; }
hold() { pointer hold $((X+$1)) $((Y+$2)) $((X+$3)) $((Y+$4)); sleep 0.8; }
drop() { pointer release $((X+$1)) $((Y+$2)); sleep 1; }
wheel() { pointer wheel $((X+$1)) $((Y+$2)) $3; sleep 1; }
customize() { se 'click menu item "Customize Layout…" of menu 1 of menu item "Layout" of menu "View" of menu bar 1'; sleep 2; }
se 'set frontmost to true'; pointer windows; full desk
se "set position of window 1 to {$X, $Y}"; se "set size of window 1 to {$W, $H}"; se 'get {position, size} of every window'
source "$here/steps.sh"
kill $pid; sleep 1
