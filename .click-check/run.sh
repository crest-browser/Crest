# The first click into a page while the address is being edited.
set -uo pipefail
here="$PWD/.click-check"; cd "$RUNNER_TEMP"; sw_vers | tail -2
if [ "$ENGINE" = webkit ]; then ditto -x -k CrestSmoke.zip smoke; app="$(ls -d "$PWD"/smoke/*.app | head -1)"; xattr -cr "$app"
else gh release download "$TAG" --dir dl --pattern 'Installer-*.dmg' || exit 1; mkdir -p mnt; hdiutil attach -nobrowse -readonly -quiet -mountpoint mnt dl/Installer-*.dmg; ditto mnt/Crest.app Crest.app; hdiutil detach -quiet mnt; app="$PWD/Crest.app"; fi
echo "APP $ENGINE $(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist") build $(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$app/Contents/Info.plist")"
swiftc -o ax "$here/ax.swift"; swiftc -o pointer "$here/pointer.swift"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$app"
X=40; Y=40; W=1360; H=860; id=click; defaults write "com.pauldavis.crest.isolated.$id" crest.onboarding.completed -bool YES
se() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid)" -e "$1" -e 'end tell' 2>&1 | tail -1; }
key() { osascript -e "tell application \"System Events\" to $1"; sleep "${2:-0.7}"; }
shot() { screencapture -x -R$X,$Y,$W,$H "$1.png"; sips -Z 1300 -s format jpeg -s formatOptions 60 "$1.png" --out "$1.jpg" >/dev/null; echo "SHOT $ENGINE-$1 $(base64 -i "$1.jpg" | tr -d '\n')"; }
layout() { se "click menu item \"$1\" of menu 1 of menu item \"Layout\" of menu \"View\" of menu bar 1"; sleep 2; }
said() { sleep 0.6; tr '\n' ';' < web.log; : > web.log; }
go() { key 'keystroke "t" using command down' 1.5; key "keystroke \"127.0.0.1:8123/p$1\""; key 'key code 36' 4; }
find_all() { ./ax "$pid" state >/dev/null; sleep 1; box=$(./ax "$pid" find "Write here" | head -1); button=$(./ax "$pid" find "Press here" | head -1); link=$(./ax "$pid" find "Follow here" | head -1); echo "PLACES box $box button $button link $link"; blank="${box%% *} $(echo "${link##* } + 110" | bc)"; }
: > web.log; python3 "$here/server.py" web.log & server=$!; sleep 1
open -n --env CREST_ISOLATED_SESSION=1 --env "CREST_ISOLATED_PERSISTENCE_ID=$id" --env CREST_USE_IN_MEMORY_CREDENTIALS=1 "$app" --args -ApplePersistenceIgnoreState YES; sleep 16
pid=$(pgrep -f "^$app/Contents/MacOS/" | head -1); echo "launched $pid"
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
for place in "Sidebar" "Top Bar"; do
  layout "$place"; find_all; short=${place%% *}
  tries nothing "$short-plain"; tries address "$short-address"; tries typed "$short-typed"
  tries newtab "$short-newtab-dimmed"
  echo "RIGHT $short"; address; ./pointer right $box 2>/dev/null; sleep 1; shot "$short-right"; said; echo; key 'key code 53'; key 'key code 53'; said >/dev/null
  echo "DRAG $short"; address; x=${blank%% *}; y=${blank##* }; ./pointer hold $(echo "$x-200" | bc) $(echo "$y-22" | bc) $x $(echo "$y-22" | bc); ./pointer release $x $(echo "$y-22" | bc); said; echo; key 'key code 53'; : > web.log
  echo "TABS $short: from $(se 'get name of window 1')"; address; key 'keystroke tab using control down' 1.5; echo "  after Control-Tab with the address open: $(se 'get name of window 1')"; shot "$short-tabs"; key 'key code 53'; key 'keystroke tab using control down' 1.5; echo "  after a plain Control-Tab: $(se 'get name of window 1')"
done
echo "ENDED $ENGINE: $pass reached the page, $bad were lost"; ls "$HOME/Library/Logs/DiagnosticReports" 2>/dev/null | grep -i crest | sed 's/^/CRASH /'
kill $pid $server; exit 0
