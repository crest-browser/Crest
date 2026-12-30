# Drags a saved, a pinned and an open tab out into a window of its own, then closes that window or quits, and
# says where each tab is afterwards. Ends green when it could look, whatever it found.
set -uo pipefail
here="$PWD/.click-check"; cd "$RUNNER_TEMP"; sw_vers | tail -2
gh release download "$TAG" --dir dl --pattern 'Installer-*.dmg' || exit 1; mkdir -p mnt; hdiutil attach -nobrowse -readonly -quiet -mountpoint mnt dl/Installer-*.dmg; ditto mnt/Crest.app Crest.app; hdiutil detach -quiet mnt; app="$PWD/Crest.app"
echo "APP $(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist") build $(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$app/Contents/Info.plist")"
swiftc -o pointer "$here/pointer.swift"; ./pointer windows | grep -E "screen|may"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$app"
X=40; Y=40; W=900; H=860
se() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid)" -e "$1" -e 'end tell' 2>&1 | tail -1; }
key() { osascript -e "tell application \"System Events\" to $1"; sleep "${2:-0.7}"; }
shot() { screencapture -x "$1.png"; sips -Z 1300 -s format jpeg -s formatOptions 55 "$1.png" --out "$1.jpg" >/dev/null; echo "SHOT $1 $(base64 -i "$1.jpg" | tr -d '\n')"; }
folder() { echo "$HOME/Library/Application Support/Crest/ControlPlane/Isolated/$(printf %s "$1" | shasum -a 256 | cut -d' ' -f1)"; }
launch() { id=$1; defaults write "com.pauldavis.crest.isolated.$id" crest.onboarding.completed -bool YES
  open -n --env CREST_ISOLATED_SESSION=1 --env "CREST_ISOLATED_PERSISTENCE_ID=$id" --env CREST_USE_IN_MEMORY_CREDENTIALS=1 "$app" --args -ApplePersistenceIgnoreState YES; sleep 16
  pid=$(pgrep -f "^$app/Contents/MacOS/" | head -1); echo "launched $id $pid"; se 'set frontmost to true'; sleep 1; }
place() { se "set position of window 1 to {$X, $Y}"; se "set size of window 1 to {$W, $H}"; sleep 1; }
go() { key 'keystroke "t" using command down' 1.5; key "keystroke \"127.0.0.1:8123/p$1\""; key 'key code 36' 4; }
look() { python3 "$here/check.py" show "$(folder "$id")" --save "$1.json" | tr '\n' ' '; echo; }
quit() { key 'keystroke "q" using command down' 3; for n in $(seq 30); do kill -0 "$pid" 2>/dev/null || break; [ $n = 8 ] && { echo "  still running, asks something"; shot "$id-quit-asks"; key 'key code 36'; }; sleep 1; done; kill -0 "$pid" 2>/dev/null && { echo "  had to be ended"; kill -9 "$pid"; }; sleep 2; }
out() { case "$1" in saved) at="155 326";; pinned) at="79 155";; open) at="124 545";; esac; ./pointer hold $at $2 $3; sleep 0.8; ./pointer release $2 $3; sleep 4; echo "  windows: $(se 'get {name, position, size} of windows')"; }
gone() { python3 - "$1.json" "$2.json" "$3" <<'P'
import json,sys
a,b=(json.load(open(p)) for p in sys.argv[1:3]); t=b.get("tabs",{}); c=b.get("closed tabs",{}); v={x[0] for x in b.get("visits",{}).values()}
lost=[k for k in a["tabs"] if k not in t]
print(f"RESULT {sys.argv[3]}: {len(a['tabs'])} tabs before, {len(t)} after")
for k in lost: print("   not among the tabs:", a["tabs"][k], "| in the Archive:", k in c, "| same address in the Archive:", any(x[1]==a["tabs"][k][1] for x in c.values()), "| address in History:", a["tabs"][k][1] in v)
for k in t:
    if k not in a["tabs"]: print("   new:", t[k])
P
}
python3 "$here/server.py" web.log & server=$!; sleep 1
for kind in saved pinned open; do echo "=== $kind, its window is closed"; launch "close-$kind"; place; go 1; go 2; sleep 3; look before; shot "$kind-1-before"
  out $kind 1050 500; look out; shot "$kind-2-out"
  se 'click menu item "Close Window" of menu 1 of menu bar item "File" of menu bar 1'; sleep 4; echo "  windows: $(se 'get {name, position} of windows')"; look closed; shot "$kind-3-closed"; gone before closed "$kind closed"
  key 'keystroke "t" using {command down, shift down}' 4; look reopened; shot "$kind-4-reopen"; gone before reopened "$kind after Reopen Closed Tab"
  quit; look quit; gone before quit "$kind after quitting"; done
echo "=== all three out, then quit"; launch quit; place; go 1; go 2; sleep 3; look before; out open 1050 640; se 'perform action "AXRaise" of (last window whose subrole is "AXStandardWindow")'
osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid)" -e "repeat with w in windows" -e "if position of w is {$X, $Y} then perform action \"AXRaise\" of w" -e "end repeat" -e "end tell"; sleep 1; out saved 1050 200
osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid)" -e "repeat with w in windows" -e "if position of w is {$X, $Y} then perform action \"AXRaise\" of w" -e "end repeat" -e "end tell"; sleep 1; out pinned 1050 420
shot all-1-out; quit; look quit; gone before quit "all three, after quitting"
launch quit; look again; shot all-2-new-start; gone before again "all three, after a new start"; quit
kill $server; ls "$HOME/Library/Logs/DiagnosticReports" 2>/dev/null | grep -i crest | sed 's/^/CRASH /'; exit 0
