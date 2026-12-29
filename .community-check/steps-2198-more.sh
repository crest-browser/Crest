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
echo "--- keyboard goes back to the page"; form; open_; esc; esc; key 'keystroke "b"'; sleep 0.8; where "after two escapes (wants ab)"; open_; key 'keystroke "l" using command down'; sleep 0.8; key 'keystroke "c"'; sleep 0.8; where "after Open Location twice (wants abc)"
open_; ./pointer click 900 600; sleep 1; ./pointer click 600 264; key 'keystroke "d"'; sleep 0.8; where "outside, then the box (wants d added)"
open_; key 'keystroke "zz"'; ./pointer click 600 264; sleep 0.1; key 'keystroke "f"'; sleep 1; where "one click straight into the box"; key 'keystroke "g"'; sleep 0.6; where "and typing on"
echo "--- pointer"; open_; ./pointer click 700 86; sleep 0.5; key 'keystroke "X"'; sleep 1; snap 50-caret; esc; esc
echo "--- two windows"; key 'keystroke "n" using command down'; sleep 4; se 'set position of window 1 to {620, 330}'; sleep 1; key 'keystroke "t" using command down'; sleep 1.5; key 'keystroke "127.0.0.1:8810/blue"'; key 'key code 36'; sleep 4; screencapture -x out/51-two.png
./pointer click 700 400; sleep 0.2; ./pointer click 100 700; sleep 1; open_; key 'keystroke "secret draft"'; sleep 1; screencapture -x out/52-edit.png
osascript -e 'tell application "Finder" to get bounds of window of desktop'; ./pointer right 765 1065; sleep 1.5; screencapture -x out/53-menu.png; ./ax "$pid" menu | head -40
q=$(./ax "$pid" item "Lock Space" | head -1); echo "lock at $q"; if [ -n "$q" ]; then ./rec "$win" "$PWD/out/54-lock.mov" 5 & recorder=$!; sleep 1.5; ./pointer click $q; wait $recorder; fi; screencapture -x out/55-locked.png; ./ax "$pid" state | head -60; ./ax "$pid" dump | grep -iE "secret|draft" | head; key 'keystroke "h"'; sleep 1; screencapture -x out/56-typed.png
echo "--- left"; kill $pid; sleep 4; spaces left; key 'keystroke "," using command down'; sleep 4; click settings-layout; sleep 4; ocrtap "Top Bar"; at=$(./ocr out/02-top.png "Search or enter website" | head -1); screencapture -x now.png; at=$(./ocr now.png "Search or enter website" | head -1); echo "field $at"; ./pointer click $(pt $at); sleep 2; screencapture -x out/57-piece.png; ./ocr out/57-piece.png | cut -d'(' -f1 | tr '\n' '|'; ocrtap "Left"; sleep 1; screencapture -x out/58-left.png
ps -p $pid | tail -1; kill $pid; ls out
