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
echo "--- click, then type at once"; page red; ./pointer click $A; key 'keystroke "127.0.0.1:8810/green"'; key 'key code 36'; sleep 4; where "typed at once"; snap 20-fast
echo "--- keyboard goes back to the page"; form; open_; esc; esc; key 'keystroke "b"'; sleep 0.8; where "after two escapes"; open_; key 'keystroke "l" using command down'; sleep 0.8; key 'keystroke "c"'; sleep 0.8; where "after Open Location twice"
open_; ./pointer click 900 600; sleep 1; key 'keystroke "d"'; sleep 0.8; where "after a click outside"; ./pointer click 640 215; key 'keystroke "e"'; sleep 0.6; where "after a click in the box"
echo "--- click outside, type at once"; open_; key 'keystroke "zz"'; ./pointer click 640 215; key 'keystroke "f"'; sleep 1; where "typed right after"; snap 21-outside
echo "--- a page that moves by itself"; key 'keystroke "t" using command down'; sleep 1.5; key 'keystroke "127.0.0.1:8810/move"'; key 'key code 36'; sleep 2.5; open_; snap 22-before-move; sleep 6; snap 23-moved; esc; snap 24-moved-escape; esc; sleep 0.6; where "moved, closed"
echo "--- the warning icon while editing"; page red; open_; ./pointer click 474 86; sleep 1.5; snap 25-warning; key 'keystroke "q"'; sleep 0.8; snap 26-warning-typed; esc; snap 27-warning-escape; esc; esc; where "after warning"
echo "--- Tab, arrows, Return"; page red; open_; key 'key code 48'; sleep 0.6; snap 28-tab-quiet; key 'keystroke "green"'; sleep 1.2; key 'key code 125'; sleep 0.5; snap 29-arrow; key 'key code 126'; key 'key code 48'; sleep 0.6; snap 30-tab-list; esc; esc; open_; key 'key code 36'; sleep 2; where "Return on the untouched address"
echo "--- another tab while editing"; open_; key 'keystroke "draft"'; sleep 0.8; key 'key code 125 using {command down, option down}'; sleep 1.5; snap 31-next-tab; where "next tab"; esc
open_; key 'keystroke "draft"'; sleep 0.8; key 'keystroke "w" using command down'; sleep 1.5; snap 32-closed-tab; where "closed tab"; esc
echo "--- another Space while editing"; page red; open_; key 'keystroke "draft"'; sleep 0.8; key 'key code 124 using {command down, option down}'; sleep 2; snap 33-next-space; where "next Space"; esc; key 'key code 123 using {command down, option down}'; sleep 2; snap 34-back; where "back"
echo "--- narrow"; se "set size of window 1 to {720, 760}"; sleep 1.5; open_; key 'keystroke "exa"'; sleep 1; snap 35-narrow; esc; esc; se "set size of window 1 to {1200, 760}"; sleep 1.5
echo "--- a recording"; record 36-edit 9; open_; sleep 0.8; key 'keystroke "example"'; sleep 1.6; esc; sleep 0.8; esc; wait $recorder
echo "--- left"; key 'keystroke "," using command down'; sleep 3; ocrtap "Appearance"; T=1 ocrtap "Search settings"; key 'keystroke "alignment"'; sleep 2; screencapture -x out/37-setting.png; ./ocr out/37-setting.png | grep -iE "align|left|center" | head; ocrtap "Left"; sleep 1; screencapture -x out/38-left-setting.png; key 'keystroke "w" using command down'; sleep 1.5; page red; snap 39-left; open_; snap 40-left-open; esc
echo "--- lock from a second window"; page red; open_; key 'keystroke "secret draft"'; sleep 1; snap 41-before-lock; key 'keystroke "n" using command down'; sleep 5; ./ax "$pid" state | grep -i window; screencapture -x out/42-two-windows.png
se 'set position of window 1 to {700, 300}'; sleep 1; screencapture -x out/43-moved.png; ./ocr out/43-moved.png "Work"; ./pointer windows | awk -v p=$pid '$2==p' | grep ' 0 {'
w=$(./pointer windows | awk -v p=$pid '$2==p' | grep ' 0 {' | head -1); echo "front $w"
ps -p $pid | tail -1; kill $pid; ls out
