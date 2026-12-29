set -uo pipefail
here="$PWD/.corner-check"; cd "$RUNNER_TEMP"; sw_vers | tail -2
gh release download "$TAG" -p '*.dmg' -O crest.dmg; hdiutil attach -nobrowse -readonly -mountpoint "$PWD/dmg" crest.dmg >/dev/null
mkdir copy; ditto "$(ls -d dmg/*.app | head -1)" copy/Crest.app; app="$PWD/copy/Crest.app"; hdiutil detach dmg >/dev/null
exe="$app/Contents/MacOS/$(defaults read "$app/Contents/Info" CFBundleExecutable)"; defaults read "$app/Contents/Info" CFBundleShortVersionString
for t in pointer ax swipe; do swiftc -O -o $t "$here/$t.swift" 2>/dev/null; done
echo '127.0.0.1 notes.test' | sudo -n tee -a /etc/hosts >/dev/null; (cd "$here" && python3 -m http.server 8123 --bind 127.0.0.1 >/dev/null 2>&1 &)
X=40; Y=40; W=1280; H=800; id=corners; pid=
se() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid)" -e "$1" -e 'end tell' 2>&1 | tail -1; }
key() { osascript -e "tell application \"System Events\" to $1"; sleep 0.8; }
esc() { key 'key code 53'; }
shot() { screencapture -x -R$X,$Y,$W,$H "$1.png"; echo "SHOT $1 $(base64 -i "$1.png" | tr -d '\n')"; }
page() { key 'keystroke "l" using command down'; key "keystroke \"notes.test:8123/$1\""; key 'key code 36'; sleep 3; }
menu() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid)" -e 'repeat with m in menu bar items of menu bar 1' -e 'repeat with i in menu items of menu 1 of m' -e "if name of i is \"$1\" then" -e 'click i' -e 'return "did it"' -e 'end if' -e 'end repeat' -e 'end repeat' -e 'end tell' 2>&1 | tail -1; sleep 2; }
defaults write "com.pauldavis.crest.isolated.$id" crest.onboarding.completed -bool YES
open -n --env CREST_ISOLATED_SESSION=1 --env "CREST_ISOLATED_PERSISTENCE_ID=$id" --env CREST_USE_IN_MEMORY_CREDENTIALS=1 "$app" --args -ApplePersistenceIgnoreState YES
sleep 16; pid=$(pgrep -f "$exe" | head -1); echo "pid $pid"; se 'set frontmost to true'; se "set position of window 1 to {$X, $Y}"; se "set size of window 1 to {$W, $H}"; sleep 1; ./pointer windows | grep "screen\|may"
page dark.html; sleep 6; screencapture -x full.png; sips -Z 1300 -s format jpeg full.png --out full.jpg >/dev/null; echo "SHOT full $(base64 -i full.jpg | tr -d '\n')"
# A local network question, where macOS asks one, has its Allow button here.
osascript -e 'tell application "System Events" to tell process "UserNotificationCenter" to click button "Allow" of window 1' 2>&1 | tail -1; sleep 1
se 'set frontmost to true'; for m in View Tabs Spaces Window File; do echo "$m: $(se "get name of every menu item of menu 1 of menu bar item \"$m\" of menu bar 1")"; done
films() { screencapture -v -V 4 -R$X,$Y,$W,$H -x "$1.mov" >/dev/null 2>&1 & local f=$!; sleep 1.5; menu "$2"; wait $f; base64 -i "$1.mov" | tr -d '\n' | fold -w 60000 | awk -v n="$1" '{print "PART " n " " NR " " $0}'; }
page dark.html; menu "Next Space"; page light.html; shot second-light
echo "SWIPE"; for d in 20 40 60 -20 -40 -60; do ./swipe $((X+140)) $((Y+640)) $d 10 3 & w=$!; sleep 1.2; shot "swipe$d"; wait $w; sleep 1.5; done
films slide-dark "Previous Space"; films slide-light "Next Space"
echo "SITE CONTROLS"; ./pointer click $((X+258)) $((Y+66)); sleep 1.5; shot site; esc
echo "LIBRARY"; ./pointer click $((X+27)) $((Y+776)); sleep 2; shot library; esc; sleep 1
echo "SPLIT"; key 'keystroke "t" using command down'; sleep 1; shot palette; esc; page dark.html; menu "Split With Next Tab"; ./pointer move $((X+700)) $((Y+400)); sleep 2; shot split
echo "RECENT"; osascript -e 'tell application "System Events"' -e 'key down control' -e 'key code 48' -e 'delay 2' -e 'end tell'; shot recent; osascript -e 'tell application "System Events" to key up control'; sleep 1
echo "PEEK IN SPLIT"; ./pointer optclick $((X+420)) $((Y+90)); sleep 3; shot peek-split; esc
echo "PREVIEW"; ./pointer move $((X+140)) $((Y+420)); sleep 3; shot preview
echo "PASS: the script ran to its end"; kill $pid; exit 0
