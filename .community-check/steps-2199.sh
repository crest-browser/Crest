# The order of Crest's windows after a click on its Dock icon, and where windows come back after a quit.
swiftc -O -o other "$here/other.swift" || exit 1
dock=$(pgrep -x Dock); osascript -e 'tell application "System Events" to set autohide of dock preferences to false' 2>&1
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
screencapture -x out/0-start.png
for i in 1 2 3; do stack blue green red; front $other; round "$i red in front, the Quick Window at the back" "1-red-$i"; done
for i in 1 2 3; do stack red green blue; front $other; round "$i Quick Window in front" "2-quick-$i"; done
stack blue red green; front $other; raise red; order "a window of Crest raised behind Other"; front $other
stack blue green red; osascript -e "tell application \"System Events\" to set visible of (first process whose unix id is $pid) to false"; sleep 2; front $other; round "hidden, red in front" 3-hidden
stack blue green red; osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to set value of attribute \"AXMinimized\" of (first window whose name starts with \"red\") to true"; sleep 3; front $other; round "red minimized" 4-minimized
for w in green blue; do osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to set value of attribute \"AXMinimized\" of (first window whose name starts with \"$w\") to true"; sleep 2; done; front $other; round "all minimized" 5-all-minimized
osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to set value of attribute \"AXMinimized\" of every window to false"; sleep 3
stack blue green red; round "Crest already in front" 6-in-front
stack blue green red; front $other; osascript -e "tell application \"System Events\" to key code 48 using command down"; sleep 3; order "Command-Tab, red was in front"
# One window filling its own desktop.
stack blue red green; key 'keystroke "f" using {control down, command down}'; sleep 5; front $other; sleep 3; round "green fills its own desktop, Other in front" 7-fullscreen
front $pid; osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to click menu item \"green\" of menu 1 of menu bar item \"Window\" of menu bar 1" 2>&1 | tail -1; sleep 3; key 'keystroke "f" using {control down, command down}'; sleep 5; put green 300 160 960 600
# Where the windows come back.
bye() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to click menu item 1 of menu 1 of menu bar item 2 of menu bar 1" >/dev/null 2>&1; key 'keystroke "q" using command down'; sleep 3; key 'key code 36'; for n in 1 2 3 4 5 6 7 8 9 10; do kill -0 $pid 2>/dev/null || break; sleep 2; done; kill -0 $pid 2>/dev/null && { echo "STILL RUNNING"; screencapture -x out/still.png; kill $pid; sleep 4; } || echo "quit"; }
again() { open -n --env CREST_ISOLATED_SESSION=1 --env CREST_ISOLATED_PERSISTENCE_ID="pr-dock" --env CREST_USE_IN_MEMORY_CREDENTIALS=1 "$app" --args --crest-control-plane "--user-data-dir=$PWD/profile-dock" --no-first-run --no-default-browser-check --use-mock-keychain -ApplePersistenceIgnoreState YES; sleep 20; pid=$(pgrep -f "$app/Contents/MacOS/" | head -1); }
kept() { defaults read "com.pauldavis.crest.isolated.pr-dock" 2>/dev/null | grep -c "launchFrames"; }
osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to click menu item \"New Private Window\" of menu 1 of menu bar item \"File\" of menu bar 1" >/dev/null 2>&1; sleep 4
echo "PLACES before quitting:"; names; bye; echo "saved entries: $(kept)"; for d in $(defaults domains | tr ',' '\n' | grep -i crest); do echo "$d: $(defaults read $d 2>/dev/null | grep -c launchFrames)"; done
again; echo "PLACES after the first relaunch:"; names; screencapture -x out/8-relaunch.png; echo "saved entries after launch: $(kept)"
sleep 15; put red 90 90 800 520; sleep 5; echo "PLACES moved:"; names; kill -9 $pid; sleep 4; again; screencapture -x out/9-asked.png; key "key code 36"; sleep 12; echo "PLACES after a crash:"; names; screencapture -x out/9-crash.png
kill $pid $other; exit 0
