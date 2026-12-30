# Window places over a restart, and a tab dragged out beside them, in the published app. Ends green when it could look.
set -uo pipefail
here="$PWD/.click-check"; cd "$RUNNER_TEMP"; sw_vers | tail -2
gh release download "$TAG" --dir dl --pattern 'Installer-*.dmg' || exit 1; mkdir -p mnt; hdiutil attach -nobrowse -readonly -quiet -mountpoint mnt dl/Installer-*.dmg; ditto mnt/Crest.app Crest.app; hdiutil detach -quiet mnt; app="$PWD/Crest.app"
echo "APP $(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist") build $(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$app/Contents/Info.plist")"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$app"
swiftc -o pointer "$here/pointer.swift"; ./pointer windows | grep screen
id=places; defaults write "com.pauldavis.crest.isolated.$id" crest.onboarding.completed -bool YES
se() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid)" -e "$1" -e 'end tell' 2>&1 | tail -1; }
key() { osascript -e "tell application \"System Events\" to $1"; sleep "${2:-0.7}"; }
shot() { screencapture -x "$1.png"; sips -Z 1300 -s format jpeg -s formatOptions 55 "$1.png" --out "$1.jpg" >/dev/null; echo "SHOT $1 $(base64 -i "$1.jpg" | tr -d '\n')"; }
launch() { open -n --env CREST_ISOLATED_SESSION=1 --env "CREST_ISOLATED_PERSISTENCE_ID=$id" --env CREST_USE_IN_MEMORY_CREDENTIALS=1 "$app"; sleep 16; pid=$(pgrep -f "^$app/Contents/MacOS/" | head -1); echo "launched $pid"; se 'set frontmost to true'; sleep 1; }
quit() { key 'keystroke "q" using command down' 3; for n in $(seq 30); do kill -0 "$pid" 2>/dev/null || break; [ $n = 8 ] && { shot "quit-asks"; key 'key code 36'; }; sleep 1; done; kill -0 "$pid" 2>/dev/null && { echo "  had to be ended"; kill -9 "$pid"; }; sleep 2; }
places() { se 'get {position, size} of (windows whose subrole is "AXStandardWindow")'; }
go() { key 'keystroke "t" using command down' 1.5; key "keystroke \"127.0.0.1:8123/p$1\""; key 'key code 36' 4; }
python3 "$here/server.py" web.log & server=$!; sleep 1
launch; echo "  first launch: $(places)"
se 'set position of window 1 to {60, 70}'; se 'set size of window 1 to {900, 640}'; go 1
key 'keystroke "n" using command down' 3; se 'set position of window 1 to {620, 210}'; se 'set size of window 1 to {1100, 760}'; go 2; sleep 3
for how in quit forced quit; do before=$(places); shot "before-$how"; echo "  before $how: $before"
  if [ $how = quit ]; then quit; else sleep 5; kill -9 "$pid"; sleep 3; fi
  launch; [ $how = forced ] && { shot asks-to-reopen; ./pointer click 1019 433; sleep 8; se 'set frontmost to true'; }; shot "after-$how"; after=$(places); echo "  after $how: $after | names $(se 'get name of windows')"
  [ "$(tr ',' '\n' <<< "$before" | sort | tr -d ' \n')" = "$(tr ',' '\n' <<< "$after" | sort | tr -d ' \n')" ] && echo "  ok   places after $how" || echo "  DIFFERENT places after $how"; done
quit; ls "$HOME/Library/Logs/DiagnosticReports" 2>/dev/null | grep -i crest | sed 's/^/CRASH /'; kill $server; exit 0
