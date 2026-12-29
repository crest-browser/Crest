# The order of Crest's windows after a click on its Dock icon, and where windows come back after a quit.
swiftc -O -o other "$here/other.swift" || exit 1
dock=$(pgrep -x Dock); osascript -e 'tell application "System Events" to set autohide of dock preferences to false' 2>&1
clang -fobjc-arc -framework CoreGraphics -framework Foundation -o displays "$here/displays.m" || exit 1
launch dock; page red
key 'keystroke "n" using command down'; sleep 5; page green
quickwin() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to click menu item \"New Quick Window\" of menu 1 of menu bar item \"File\" of menu bar 1" 2>&1 | tail -1; sleep 4; }
quickwin; key 'keystroke "127.0.0.1:8810/blue"'; sleep 0.5; key 'key code 36'; sleep 5
names() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get {name, position, size} of every window" 2>&1; }
echo "start:"; names
./other Other 700 100 & other=$!; sleep 3
front() { osascript -e "tell application \"System Events\" to set frontmost of (first process whose unix id is $1) to true"; sleep 1.5; }
raise() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to perform action \"AXRaise\" of (first window whose name starts with \"$1\")" >/dev/null 2>&1; sleep 1; }
put() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid)" -e "set size of (first window whose name starts with \"$1\") to {$4, $5}" -e "set position of (first window whose name starts with \"$1\") to {$2, $3}" -e 'end tell' 2>&1; sleep 1; }
put red 40 60 900 560; put green 300 160 960 600; put blue 160 260 720 480
order() { echo "ORDER $VERSION $1"; ./pointer windows | tr -d '\n' | sed 's/}/}\n/g' | grep -E "^ *[0-9]+ ($pid|$other) .* 0 " | awk -v c=$pid '{ who = ($2==c ? "Crest" : "Other"); x=$0; sub(/.*X[" ]*= */,"",x); sub(/;.*/,"",x); print "   ", who, (x==40 ? "red" : (x==300 ? "green" : (x==160 ? "blue Quick Window" : ("x " x)))) }'; echo "    key: $(osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get name of (value of attribute \"AXFocusedWindow\")" 2>&1)  hidden: $(osascript -e "tell application \"System Events\" to get visible of (first process whose unix id is $pid)")"; }
dockclick() { at=$(./ax $dock find "Crest Check" | head -1); [ -z "$at" ] && { echo "NO DOCK ICON"; ./ax $dock dump | head -30; return; }; ./pointer click $at; sleep 3; }
stack() { front $pid; for w in "$@"; do raise "$w"; done; }
round() { order "$1, before"; dockclick; order "$1, after the Dock click"; screencapture -x "out/$2.png"; }
bye() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to click menu item 1 of menu 1 of menu bar item 2 of menu bar 1" >/dev/null 2>&1; key 'keystroke "q" using command down'; sleep 3; key 'key code 36'; for n in 1 2 3 4 5 6 7 8 9 10; do kill -0 $pid 2>/dev/null || break; sleep 2; done; kill -0 $pid 2>/dev/null && { echo "STILL RUNNING"; screencapture -x out/still.png; kill $pid; sleep 4; } || echo "quit"; }
again() { open -n --env CREST_ISOLATED_SESSION=1 --env CREST_ISOLATED_PERSISTENCE_ID="pr-dock" --env CREST_USE_IN_MEMORY_CREDENTIALS=1 "$app" --args --crest-control-plane "--user-data-dir=$PWD/profile-dock" --no-first-run --no-default-browser-check --use-mock-keychain -ApplePersistenceIgnoreState YES; sleep 20; pid=$(pgrep -f "$app/Contents/MacOS/" | head -1); }
for i in 1 2 3; do stack blue red green; front $other; round "$i green, the newer browser window, in front" "10-green-$i"; done
# Another app fills its own desktop, and Crest is reopened from there.
stack red green blue; front $other; key_other() { osascript -e "tell application \"System Events\" to $1"; }
osascript -e "tell application \"System Events\" to tell (first process whose unix id is $other) to set value of attribute \"AXFullScreen\" of window 1 to true"; sleep 5; screencapture -x out/11-other-full.png
open -a "$app"; sleep 5; order "Other fills its own desktop, Crest reopened"; screencapture -x out/12-reopened.png
kill $other; sleep 3
# Displays to the left and to the right of the main one.
./displays > displays.log 2>&1 & screens=$!; sleep 8; cat displays.log
kept() { defaults read "com.pauldavis.crest.isolated.pr-dock" 2>/dev/null | grep -c launchFrames; }
rounds() { for i in 1 2 3; do put red -1500 $((60 + i * 20)) 900 560; put green $((2000 + i * 20)) 120 960 600; echo "PLACES $1 $i set:"; names; bye; echo "saved after quit: $(kept)"; again; echo "saved after launch: $(kept)"; echo "PLACES $1 $i after:"; names; [ $i = 1 ] && for d in 1 2 3; do screencapture -x -D$d "out/13-$1-display$d.png"; done; done; }
rounds "three displays"
# The displays go away while Crest is closed.
put red -1500 100 900 560; put green 2040 120 960 600; echo "PLACES before the displays go:"; names; bye; kill $screens; sleep 8; again; echo "PLACES without the displays:"; names; screencapture -x out/14-gone.png
kill $pid; exit 0
