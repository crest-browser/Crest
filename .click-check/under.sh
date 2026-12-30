# Test only: what lies under a press beside the open address, read with the debugger. Ends green when it could look.
set -uo pipefail
here="$PWD/.click-check"; cd "$RUNNER_TEMP"; sw_vers | tail -2
gh release download "$TAG" --dir dl --pattern 'Installer-*.dmg' || exit 1; mkdir -p mnt; hdiutil attach -nobrowse -readonly -quiet -mountpoint mnt dl/Installer-*.dmg; ditto mnt/Crest.app Crest.app; hdiutil detach -quiet mnt; app="$PWD/Crest.app"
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
clang -dynamiclib -fobjc-arc -framework AppKit -framework QuartzCore -o under.dylib "$here/under.m" || exit 1
codesign -f -s - "$app" 2>&1 | tail -1; bin="$app/Contents/MacOS/$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$app/Contents/Info.plist")"
for turns in "" 1; do
echo "=== turns [$turns]"; rm -f under.log; touch under.log; export UNDER_LOG="$PWD/under.log" UNDER_APP="/$(basename "$bin")"; [ -n "$turns" ] && export UNDER_TURNS=1
CREST_ISOLATED_SESSION=1 CREST_ISOLATED_PERSISTENCE_ID=$id$turns CREST_USE_IN_MEMORY_CREDENTIALS=1 DYLD_INSERT_LIBRARIES="$PWD/under.dylib" "$bin" -ApplePersistenceIgnoreState YES > app.log 2>&1 & pid=$!
defaults write "com.pauldavis.crest.isolated.$id$turns" crest.onboarding.completed -bool YES
sleep 18; echo "launched $pid $(ps -p $pid -o comm= | tail -1)"; cat under.log; tail -3 app.log
se 'set frontmost to true'; se "set position of window 1 to {$X, $Y}"; se "set size of window 1 to {$W, $H}"; sleep 1
go 1; go 2; layout "Top Bar"; ./ax "$pid" state >/dev/null; sleep 1; ./ax "$pid" state >/dev/null
box=$(./ax "$pid" find "Write here" | head -1); link=$(./ax "$pid" find "Follow here" | head -1); echo "PLACES box $box link $link"
for how in closed click click right middle; do
  esc; esc; [ $how = closed ] || open_; [ $how = middle ] && shot "open$turns"; : > under.log; : > web.log
  h=$how; [ $how = closed ] && h=click; ./pointer $h $box; sleep 1; echo "--- $how, page heard: $(said)"; cut -c1-420 under.log
done
kill $pid; sleep 3; done
echo "RESULT looked"; kill $server; exit 0
