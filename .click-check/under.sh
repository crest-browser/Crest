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
cat > dbg.plist <<'P'
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"><plist version="1.0"><dict><key>com.apple.security.get-task-allow</key><true/></dict></plist>
P
codesign -f -s - --entitlements dbg.plist "$app" 2>&1 | tail -2; sudo DevToolsSecurity -enable; csrutil status
open -n --env CREST_ISOLATED_SESSION=1 --env "CREST_ISOLATED_PERSISTENCE_ID=$id" --env CREST_USE_IN_MEMORY_CREDENTIALS=1 "$app" --args -ApplePersistenceIgnoreState YES; sleep 16
pid=$(pgrep -f "^$app/Contents/MacOS/" | head -1); echo "launched $pid"
se 'set frontmost to true'; se "set position of window 1 to {$X, $Y}"; se "set size of window 1 to {$W, $H}"; sleep 1
go 1; go 2; layout "Top Bar"; ./ax "$pid" state >/dev/null; sleep 1; ./ax "$pid" state >/dev/null
box=$(./ax "$pid" find "Write here" | head -1); link=$(./ax "$pid" find "Follow here" | head -1); echo "PLACES box $box link $link"
open_; shot open
for n in 1 2 3; do rm -f ready; echo "--- look $n"
  PID=$pid PX=${box%% *} PY=${box##* } perl -e 'alarm 60; exec @ARGV' sudo -E xcrun lldb -b -o "command script import $here/under.py" > under.log 2>&1 & look=$!
  for i in $(seq 100); do [ -e ready ] && break; sleep 0.3; done; sleep 0.5; : > web.log; ./pointer click $box; wait $look; grep -E "LOOK|rror" under.log | cut -c1-600; echo "  page heard: $(said) | open: $(./ax "$pid" state | grep -c palette)"
  esc; esc; open_
done
shot end; echo "RESULT looked"; kill $server $pid; exit 0
