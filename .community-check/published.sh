# Where windows come back on three displays, in an app as we published it: PUBLISHED names its release and disk image.
curl -fsSL -o published.dmg "https://github.com/crest-browser/Crest/releases/download/$PUBLISHED" || exit 1
mkdir -p mount published; hdiutil attach -nobrowse -readonly -mountpoint "$PWD/mount" published.dmg | tail -1; found=$(find "$PWD/mount" -maxdepth 1 -name "*.app" | head -1); ditto "$found" "published/$(basename "$found")"; hdiutil detach "$PWD/mount" >/dev/null
app="$PWD/published/$(basename "$found")"; codesign -dv "$app" 2>&1 | grep -E "Identifier|Authority|Team"; defaults read "$app/Contents/Info.plist" CFBundleShortVersionString; defaults read "$app/Contents/Info.plist" CFBundleVersion
clang -fobjc-arc -framework CoreGraphics -framework Foundation -o displays "$here/displays.m" || exit 1
launch dock; page red
key 'keystroke "n" using command down'; sleep 5; page green
names() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get {name, position, size} of every window" 2>&1; }
put() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid)" -e "set size of (first window whose name starts with \"$1\") to {$4, $5}" -e "set position of (first window whose name starts with \"$1\") to {$2, $3}" -e 'end tell' 2>&1; sleep 1; }
echo "start:"; names; screencapture -x out/0-start.png
bye() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to click menu item 1 of menu 1 of menu bar item 2 of menu bar 1" >/dev/null 2>&1; key 'keystroke "q" using command down'; sleep 3; key 'key code 36'; for n in 1 2 3 4 5 6 7 8 9 10; do kill -0 $pid 2>/dev/null || break; sleep 2; done; kill -0 $pid 2>/dev/null && { echo "STILL RUNNING"; screencapture -x out/still.png; kill $pid; sleep 4; } || echo "quit"; }
again() { open -n --env CREST_ISOLATED_SESSION=1 --env CREST_ISOLATED_PERSISTENCE_ID="pr-dock" --env CREST_USE_IN_MEMORY_CREDENTIALS=1 "$app" --args --crest-control-plane "--user-data-dir=$PWD/profile-dock" --no-first-run --no-default-browser-check --use-mock-keychain -ApplePersistenceIgnoreState YES; sleep 20; pid=$(pgrep -f "$app/Contents/MacOS/" | head -1); }
./displays > displays.log 2>&1 & screens=$!; sleep 8; cat displays.log
rounds() { for i in 1 2 3; do put red -1500 $((60 + i * 20)) 900 560; put green $((2000 + i * 20)) 120 960 600; echo "PLACES $1 $i set:"; names; bye; again; echo "PLACES $1 $i after:"; names; [ $i = 1 ] && for d in 1 2 3; do screencapture -x -D$d "out/13-$1-display$d.png"; done; done; }
rounds published
kill $pid $screens; exit 0
