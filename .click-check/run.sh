# The first click into a page while the address is being edited.
# With PID and APP_PATH set it uses an app that already runs, and leaves it running.
set -uo pipefail
here="$PWD/.click-check"; cd "$RUNNER_TEMP"; sw_vers | tail -2
if [ -n "${APP_PATH:-}" ]; then app="$APP_PATH"
elif [ -f CrestSmoke.zip ]; then rm -rf smoke; ditto -x -k CrestSmoke.zip smoke; app="$(ls -d "$PWD"/smoke/*.app | head -1)"; xattr -cr "$app"
else gh release download "$TAG" --dir dl --pattern 'Installer-*.dmg' || exit 1; mkdir -p mnt; hdiutil attach -nobrowse -readonly -quiet -mountpoint mnt dl/Installer-*.dmg; ditto mnt/Crest.app Crest.app; hdiutil detach -quiet mnt; app="$PWD/Crest.app"; fi
echo "APP $ENGINE $(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist") build $(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$app/Contents/Info.plist")"
swiftc -o ax "$here/ax.swift"; swiftc -o pointer "$here/pointer.swift"
[ -n "${PID:-}" ] || /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$app"
X=40; Y=40; W=1360; H=860; id=click; [ -n "${PID:-}" ] || defaults write "com.pauldavis.crest.isolated.$id" crest.onboarding.completed -bool YES
se() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid)" -e "$1" -e 'end tell' 2>&1 | tail -1; }
key() { osascript -e "tell application \"System Events\" to $1"; sleep "${2:-0.7}"; }
shot() { screencapture -x -R$X,$Y,$W,$H "$1.png"; sips -Z 1300 -s format jpeg -s formatOptions 60 "$1.png" --out "$1.jpg" >/dev/null; echo "SHOT $ENGINE-$1 $(base64 -i "$1.jpg" | tr -d '\n')"; }
layout() { se "click menu item \"$1\" of menu 1 of menu item \"Layout\" of menu \"View\" of menu bar 1"; sleep 2; }
said() { sleep 0.6; tr '\n' ';' < web.log; : > web.log; }
go() { key 'keystroke "t" using command down' 1.5; key "keystroke \"127.0.0.1:8123/p$1\""; key 'key code 36' 4; }
find_all() { ./ax "$pid" state >/dev/null; sleep 1; box=$(./ax "$pid" find "Write here" | head -1); button=$(./ax "$pid" find "Press here" | head -1); link=$(./ax "$pid" find "Follow here" | head -1); echo "PLACES box $box button $button link $link"; blank="${box%% *} $(echo "${link##* } + 80" | bc)"; }
: > web.log; python3 "$here/server.py" web.log & server=$!; sleep 1
[ -n "${PID:-}" ] || { open -n --env CREST_ISOLATED_SESSION=1 --env "CREST_ISOLATED_PERSISTENCE_ID=$id" --env CREST_USE_IN_MEMORY_CREDENTIALS=1 "$app" --args --crest-control-plane "--user-data-dir=$PWD/profile-$id" --no-first-run --no-default-browser-check --use-mock-keychain -ApplePersistenceIgnoreState YES; sleep 16; }
pid=${PID:-$(pgrep -f "$app/Contents/MacOS/" | head -1)}; echo "launched $pid"
se 'set frontmost to true'; se "set position of window 1 to {$X, $Y}"; se "set size of window 1 to {$W, $H}"; sleep 1
go 1; go 2; shot opened
pass=0; bad=0
verdict() { case "$3" in *"$2"*) echo "  ok   $1 | $3"; pass=$((pass+1)) ;; *) echo "  LOST $1 | $3"; bad=$((bad+1)) ;; esac; }
tries() { for n in 1 2 3; do for what in box button link; do
  at="${!what}"; case $what in box) want="mousedown Write here";; button) want="click Press here";; link) want="click Follow here";; esac
  ./pointer click $blank; sleep 0.5; : > web.log
  $1; [ $n = 1 ] && [ $what = box ] && shot "$2-open"
  ./pointer click $at; sleep 0.7; [ $what = box ] && key 'keystroke "a"' 0.3
  [ $n = 1 ] && [ $what = box ] && shot "$2-after"
  verdict "$2 $what $n" "$want" "$(said)"
  ./pointer click $at; sleep 0.4; [ $what = box ] && key 'keystroke "b"' 0.3; echo "       second click | $(said)"
done; done; }
nothing() { :; }
address() { key 'keystroke "l" using command down' 1; }
typed() { address; key 'keystroke "exam"' 0.8; }
newtab() { key 'keystroke "t" using command down' 1; }
drag() { x=${blank%% *}; y=${blank##* }; l=$(echo "$x-205" | bc); t=$(echo "$y-14" | bc); ./pointer hold $l $t $x $t; ./pointer release $x $t; }
title() { se 'get name of first window whose subrole is "AXStandardWindow"'; }
row() { case "$1" in "Page 2") echo "$((X+65)) $((Y+419))";; *) echo "$((X+65)) $((Y+461))";; esac; }
dimmed() { for n in 1 2 3; do newtab; : > web.log; [ $n = 1 ] && shot dimmed; ./pointer click $blank; echo "  dimmed card $n, first click (closes only): $(said)"; ./pointer click $blank; echo "       second click | $(said)"; done; }
layout "Top Bar"; find_all
[ -n "${SHORT:-}" ] || { tries nothing plain; tries address address; tries typed typed; dimmed; }
for n in 1 2 3; do echo "DRAG $n"; ./pointer click $blank; sleep 0.5; : > web.log; drag; echo "  plain: $(said)"; ./pointer click $blank; sleep 0.5; : > web.log; address; drag; [ $n = 1 ] && shot drag; echo "  address: $(said)"; key 'key code 53'
  echo "RIGHT $n"; address; : > web.log; ./pointer right $box; sleep 1; [ $n = 1 ] && shot right; echo "  address: $(said)"; key 'key code 53'; key 'key code 53'
  echo "SIDEBAR $n from $(title)"; address; row=$(row "Page 1"); ./pointer click $row; sleep 1; echo "  first click on the other tab's row at $row: $(title)"; [ $n = 1 ] && shot sidebar; ./pointer click $row; sleep 1; echo "  second: $(title)"; row=$(row "Page 2"); ./pointer click $row; sleep 1; echo "  back: $(title)"
  echo "TABS $n from $(title)"; key 'keystroke tab using control down' 1.5; echo "  plain Control-Tab: $(title)"; key 'keystroke tab using control down' 1.5; echo "  again: $(title)"; address; key 'keystroke tab using control down' 1.5; echo "  with the address open: $(title)"; ./pointer click $(row "Page 2"); sleep 1; ./pointer click $blank; sleep 0.5; done
echo "ENDED $ENGINE: $pass reached the page, $bad were lost"; ls "$HOME/Library/Logs/DiagnosticReports" 2>/dev/null | grep -i crest | sed 's/^/CRASH /'
kill $server; [ -n "${PID:-}" ] || kill $pid; exit 0
