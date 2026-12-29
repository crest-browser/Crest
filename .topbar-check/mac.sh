set -uo pipefail
avconvert() { :; } # no films in the log
here="$PWD/.topbar-check"; cd "$RUNNER_TEMP"; sw_vers | tail -2; ditto -x -k CrestSmoke.zip smoke; app="$PWD/smoke/CrestNativeCore.app"; xattr -cr "$app"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$app"
swiftc -O -o frames "$here/frames.swift"; swiftc -O -o pointer "$here/pointer.swift"; swiftc -O -o ax "$here/ax.swift" 2>/dev/null
echo 'import AppKit; print("reduces motion:", NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)' > rm.swift; swiftc -o rm-check rm.swift; ./rm-check
defaults read com.apple.universalaccess 2>&1 | head -20; defaults write com.apple.universalaccess reduceMotion -bool false; defaults write com.apple.Accessibility ReduceMotionEnabled -bool false; sudo -n defaults write "$HOME/Library/Preferences/com.apple.universalaccess" reduceMotion -bool false; killall cfprefsd; sleep 2; ./rm-check
id=topbar; defaults write "com.pauldavis.crest.isolated.$id" crest.onboarding.completed -bool YES
X=40; Y=40; W=1360; H=860
se() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid)" -e "$1" -e 'end tell' 2>&1 | tail -1; }
launch() { open -n --env CREST_ISOLATED_SESSION=1 --env "CREST_ISOLATED_PERSISTENCE_ID=$id" --env CREST_USE_IN_MEMORY_CREDENTIALS=1 "$app" --args -ApplePersistenceIgnoreState YES
  sleep 16; pid=$(pgrep -f "$app/Contents/MacOS/CrestNativeCore" | head -1); echo "launched as $pid"; se 'set frontmost to true'; se "set position of window 1 to {$X, $Y}"; se "set size of window 1 to {$W, $H}"; sleep 2; }
quit() { se 'set frontmost to true'; osascript -e 'tell application "System Events" to keystroke "q" using command down'; for _ in $(seq 100); do kill -0 $pid 2>/dev/null || { echo quit; return; }; sleep 0.2; done; echo "STILL RUNNING"; }
shot() { screencapture -x -R$X,$Y,$W,$H "$1.png"; sips -s format jpeg -s formatOptions 60 "$1.png" --out "$1.jpg" >/dev/null; echo "SHOT $VERSION-$1 $(base64 -i "$1.jpg" | tr -d '\n')"; }
layout() { se "click menu item \"$1\" of menu 1 of menu item \"Layout\" of menu \"View\" of menu bar 1"; sleep 2; }
key() { osascript -e "tell application \"System Events\" to $1"; sleep 0.8; }
esc() { key 'key code 53'; }
at() { ./pointer click $((X+$1)) $((Y+$2)); sleep ${3:-1}; }
away() { ./pointer glide $((X+700)) $((Y+30)) $((X+700)) $((Y+420)); sleep 0.9; }
out() { ./pointer glide $((X+700)) $((Y+420)) $((X+700)) $((Y+1)); sleep 0.9; }
title() { se 'get name of window 1'; }
page() { key 'keystroke "l" using command down'; key "keystroke \"127.0.0.1:8123/$1\""; key 'key code 36'; sleep 3; }
film() { away; screencapture -v -V 4 -R$X,$Y,$W,$H -x "$1.mov" >/dev/null 2>&1 & local f=$!; sleep 1.6; ./pointer glide $((X+700)) $((Y+420)) $((X+700)) $((Y+1)); sleep 0.9; ./pointer glide $((X+700)) $((Y+30)) $((X+700)) $((Y+420)); wait $f; ls -la "$1.mov"
  s=$(sysctl -n hw.model); ./frames "$1.mov" "$1-frames.png" 0 $((W)) 130; sips -s format jpeg -s formatOptions 60 "$1-frames.png" --out "$1-frames.jpg" >/dev/null; echo "SHOT $VERSION-$1-frames $(base64 -i "$1-frames.jpg" | tr -d '\n')"
  avconvert -s "$1.mov" -o "$1.mp4" -p Preset1920x1080 --replace >/dev/null 2>&1; [ -s "$1.mp4" ] && base64 -i "$1.mp4" | tr -d '\n' | fold -w 60000 | awk -v n="$VERSION-$1" '{print "PART " n " " NR " " $0}'; }
(cd "$here" && python3 -m http.server 8123 --bind 127.0.0.1 >/dev/null 2>&1 &)
launch; page page.html; at 861 399; sleep 8; at 861 399; at 854 390; shot prompt; ./pointer windows | grep -v " 25 " | head; se 'get name of every menu item of menu "View" of menu bar 1'; se 'get name of every menu item of menu 1 of menu item "Layout" of menu "View" of menu bar 1'
hides() { layout "Customize Layout…"; ./ax "$pid" "Top" | head -5; ./ax "$pid" "Top" "Hide Until Pointed At"; sleep 1; shot "$1-editor"; esc; esc; sleep 1; }
layout "Top Bar"; hides topbar; away; shot topbar-away; out; shot topbar-out; film topbar
echo "BUTTONS"; out; ./ax "$pid" "close" | head -3; se 'get {position, size} of every button of window 1'
echo "PRESS"; away; echo "before: $(title)"; for y in 14 20 40 60 80; do ./pointer glide $((X+700)) $((Y+420)) $((X+700)) $((Y+1)); sleep 0.7; ./pointer glide $((X+700)) $((Y+30)) $((X+700)) $((Y+y+50)); ./pointer click $((X+700)) $((Y+y+50)); sleep 0.6; echo "pressed at $((y+50)): $(title)"; done
echo "PEEK"; away; ./pointer optclick $((X+558)) $((Y+92)); sleep 2.5; ./pointer move $((X+700)) $((Y+420)); sleep 1; shot topbar-peek-away; out; shot topbar-peek-out; esc; sleep 1
echo "SPLIT"; key 'keystroke "t" using command down'; esc; page page.html?two
osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid)" -e 'repeat with m in menu bar items of menu bar 1' -e 'repeat with i in menu items of menu 1 of m' -e 'if name of i is "Split With Next Tab" then' -e 'click i' -e 'return "split from the menu " & name of m' -e 'end if' -e 'end repeat' -e 'end repeat' -e 'end tell' 2>&1 | tail -1
sleep 2; away; shot split-away; out; shot split-out; film split
layout "Tab Strip"; hides tabstrip; away; shot tabstrip-away; out; shot tabstrip-out; film tabstrip
echo "PASS: the script ran to its end"; kill $pid; log show --last 6m --predicate 'process == "CrestNativeCore" AND messageType >= error' --style compact 2>/dev/null | grep -i "swiftui\|modifying\|cycle" | sort -u | head -5; exit 0
