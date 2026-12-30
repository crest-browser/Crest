# Command, middle, right and plain clicks with the address closed and open, in the published app. Ends green when it could look.
set -uo pipefail
here="$PWD/.click-check"; cd "$RUNNER_TEMP"; sw_vers | tail -2
if [ -f CrestSmoke.zip ]; then rm -rf smoke2; ditto -x -k CrestSmoke.zip smoke2; app="$(ls -d "$PWD"/smoke2/*.app | head -1)"; xattr -cr "$app"
else gh release download "$TAG" --dir dl --pattern 'Installer-*.dmg' || exit 1; mkdir -p mnt; hdiutil attach -nobrowse -readonly -quiet -mountpoint mnt dl/Installer-*.dmg; ditto mnt/Crest.app Crest.app; hdiutil detach -quiet mnt; app="$PWD/Crest.app"; fi
echo "APP $(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist") build $(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$app/Contents/Info.plist")"
swiftc -o ax "$here/ax.swift"; swiftc -o pointer "$here/pointer.swift"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$app"
X=40; Y=40; W=1360; H=860; id=address; defaults write "com.pauldavis.crest.isolated.$id" crest.onboarding.completed -bool YES
se() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid)" -e "$1" -e 'end tell' 2>&1 | tail -1; }
key() { osascript -e "tell application \"System Events\" to $1"; sleep "${2:-0.7}"; }
type() { key "keystroke \"$1\"" "${2:-1}"; }
shot() { screencapture -x -R$X,$Y,$W,$H "$1.png"; sips -Z 1300 -s format jpeg -s formatOptions 60 "$1.png" --out "$1.jpg" >/dev/null; echo "SHOT $1 $(base64 -i "$1.jpg" | tr -d '\n')"; }
layout() { se "click menu item \"$1\" of menu 1 of menu item \"Layout\" of menu \"View\" of menu bar 1"; sleep 2; }
said() { sleep 0.6; tr '\n' ';' < web.log; : > web.log; }
focus() { ./ax "$pid" focus; }
title() { se 'get name of first window whose subrole is "AXStandardWindow"'; }
open_() { key 'keystroke "l" using command down' 1; }
enter() { key 'key code 36' 3; }
esc() { key 'key code 53'; }
go() { key 'keystroke "t" using command down' 1.5; type "127.0.0.1:8123/p$1"; enter; }
pass=0; bad=0
want() { case "$3" in *"$2"*) echo "  ok   $1 | $3"; pass=$((pass+1)) ;; *) echo "  FAIL $1 | wanted: $2 | $3"; bad=$((bad+1)) ;; esac; }
away() { esc; esc; esc; ./pointer click $blank; sleep 0.5; : > web.log; }
: > web.log; python3 "$here/server.py" web.log & server=$!; sleep 1
open -n --env CREST_ISOLATED_SESSION=1 --env "CREST_ISOLATED_PERSISTENCE_ID=$id" --env CREST_USE_IN_MEMORY_CREDENTIALS=1 "$app" --args --crest-control-plane "--user-data-dir=$PWD/profile-$id" --no-first-run --no-default-browser-check --use-mock-keychain -ApplePersistenceIgnoreState YES; sleep 16
pid=$(pgrep -f "$app/Contents/MacOS/" | head -1); echo "launched $pid"
se 'set frontmost to true'; se "set position of window 1 to {$X, $Y}"; se "set size of window 1 to {$W, $H}"; sleep 1
./pointer windows | grep may; go 1; go 2; layout "Top Bar"; ./ax "$pid" state | grep -iE "address|text:" ; sleep 1; ./ax "$pid" state >/dev/null
box=$(./ax "$pid" find "Write here" | head -1); link=$(./ax "$pid" find "Follow here" | head -1); blank="${box%% *} $(echo "${link##* } + 80" | bc)"; echo "PLACES box $box link $link blank $blank"

rows() { ./ax "$pid" state | grep -cE "Button.*Page [0-9]"; }
closed() { :; }
typed() { open_; type exam; }
names() { ./ax "$pid" state >/dev/null; for q in 1 2 7 8; do ./ax "$pid" find "Page $q" | awk -v x=$((X+230)) -v q=$q '$1<x{print "Page " q; exit}'; done | tr '\n' ' '; }
for state in closed typed open_; do go 7; go 8; away; before="$(names)"; at=$(./ax "$pid" find "Page 7" | awk -v x=$((X+230)) '$1<x' | head -1); $state; ./pointer middle $at; sleep 1.5; echo "  SIDEBAR middle click on Page 7 at $at, $state: tabs before $before after $(names) | $(title)"; [ $state = open_ ] && shot sidebar-middle; away; echo "     once the address is closed: $(names)"; key 'keystroke "w" using command down' 1; done
go 2; sleep 1; ./ax "$pid" state >/dev/null; box=$(./ax "$pid" find "Write here" | head -1); link=$(./ax "$pid" find "Follow here" | head -1); blank="${box%% *} $(echo "${link##* } + 80" | bc)"; echo "PLACES box $box link $link blank $blank"
[ -n "${ONLY_SIDEBAR:-}" ] && { echo "RESULT looked"; kill $server $pid; exit 0; }
for n in 1 2 3; do for state in closed open_ typed; do for how in click cmdclick middle right; do for what in link box blank; do
  away; $state; : > web.log; ./pointer $how ${!what}; sleep 1; echo "  CLICK $n $state $how $what: $(said) | $(title)"; key 'key code 53' 0.4
done; done; done; done
shot clicks-end; ./ax "$pid" state | grep -E "Page [0-9]"
echo "RESULT looked"; ls "$HOME/Library/Logs/DiagnosticReports" 2>/dev/null | grep -i crest | sed 's/^/CRASH /'
kill $server $pid; exit 0
