# Editing the address in the top bar. First run finds the way to a top bar.
. "$here/spaces.sh"; swiftc -O -o ocr "$here/ocr.swift"; spaces bar
ocrtap() { screencapture -x now.png; f=$(./ocr now.png "$1"); [ -z "$f" ] && { echo "MISSING $1"; return 1; }; set -- $f; b=$(osascript -e 'tell application "Finder" to get bounds of window of desktop' | tr -d ,); set -- $1 $2 $b; ./pointer click $(awk -v x=$1 -v y=$2 -v w=$5 -v h=$6 'BEGIN{printf "%d %d", x*w, y*h}'); sleep ${T:-1.5}; }
snap() { sleep 0.3; screencapture -x -R$X,$Y,$WW,$HH "out/$1.png"; echo "SAY $1 | $(./ax "$pid" state | grep -iE 'FOCUSED|text:' | tr '\n' ' ' | cut -c1-260)"; }
key 'keystroke "," using command down'; sleep 4; click settings-layout; sleep 4; screencapture -x out/01-layout.png; ./ocr out/01-layout.png | cut -d'(' -f1 | tr '\n' '|'
ocrtap "Top Bar"; screencapture -x out/02-top.png; ./ocr out/02-top.png | cut -d'(' -f1 | tr '\n' '|'
ocrtap "Done" || ocrtap "Apply"; sleep 2; screencapture -x out/03-after.png; key 'keystroke "w" using command down'; sleep 2; se 'set frontmost to true'
A="700 86"; open_() { key 'keystroke "l" using command down'; sleep 1; }
esc() { key 'key code 53'; sleep 0.7; }
where() { echo "SAY where $1 | $(./ax "$pid" dump | grep -E 'address-display' | cut -c1-140 | tr '\n' ' ') $(./ax "$pid" state | grep -iE 'Window|SELECTED|FOCUSED' | tr '\n' ' ' | cut -c1-260)"; }
form() { page form; ./pointer click 640 215; sleep 0.6; key 'keystroke "a"'; sleep 0.6; where "form ready"; }
pt() { b=$(osascript -e 'tell application "Finder" to get bounds of window of desktop' | tr -d ,); set -- $1 $2 $b; awk -v x=$1 -v y=$2 -v w=$5 -v h=$6 'BEGIN{printf "%d %d", x*w, y*h}'; }
form() { page form; ./pointer click 600 264; sleep 0.6; key 'keystroke "a"'; sleep 0.6; where "form ready"; }
page form; echo "--- two windows"; key 'keystroke "n" using command down'; sleep 4; se 'set position of window 1 to {620, 330}'; sleep 1
key 'keystroke "," using command down'; sleep 4; click settings-spaces; sleep 3; screencapture -x out/71-manager.png; ./ax "$pid" dump | grep -iE "space-(board|manager|settings)" | head -40
menu() { ./ax "$pid" find space-settings-menu | head -1; }
[ -n "$(menu)" ] || { echo "opening the card"; click space-board-settings; sleep 2; }
screencapture -x out/72-page.png; echo "menu at $(menu)"
se 'perform action "AXRaise" of window 2'; sleep 1; ./pointer click 300 740; sleep 1; open_; key 'keystroke "secret draft"'; sleep 1; screencapture -x out/73-edit.png; ./ax "$pid" state | grep -iE "window|text:|FOCUSED" | head
./pointer click 1500 1080; sleep 1.5; screencapture -x out/74-other-window.png; ./ax "$pid" state | grep -iE "window|text:|FOCUSED" | head
click space-settings-menu; sleep 1.5; screencapture -x out/75-menu.png; q=$(./ax "$pid" item "Lock Space" | head -1); echo "lock at $q"
if [ -n "$q" ]; then ./pointer click $q; for i in 1 2 3 4 5 6; do screencapture -x out/76-lock-$i.png; sleep 0.25; done; sleep 2; fi
screencapture -x out/77-locked.png; echo "after the lock:"; ./ax "$pid" state | head -40; ./ax "$pid" dump | grep -iE "secret|draft|8810" | head; ./ax "$pid" state | grep -iE "secret|draft|8810"
ps -p $pid | tail -1; kill $pid; ls out
