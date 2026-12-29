# The author's branch with our fixes: narrow lists, a page that moves by itself, the field's spoken name.
. "$here/spaces.sh"; swiftc -O -o ocr "$here/ocr.swift"; spaces bar
ocrtap() { screencapture -x now.png; f=$(./ocr now.png "$1"); [ -z "$f" ] && { echo "MISSING $1"; return 1; }; set -- $f; b=$(osascript -e 'tell application "Finder" to get bounds of window of desktop' | tr -d ,); set -- $1 $2 $b; ./pointer click $(awk -v x=$1 -v y=$2 -v w=$5 -v h=$6 'BEGIN{printf "%d %d", x*w, y*h}'); sleep ${T:-1.5}; }
snap() { sleep 0.3; screencapture -x -R$X,$Y,$WW,$HH "out/$1.png"; echo "SAY $1 | $(./ax "$pid" state | grep -iE 'FOCUSED|text:' | tr '\n' ' ' | cut -c1-260)"; }
key 'keystroke "," using command down'; sleep 4; click settings-layout; sleep 4; screencapture -x out/01-layout.png; ./ocr out/01-layout.png | cut -d'(' -f1 | tr '\n' '|'
ocrtap "Top Bar"; screencapture -x out/02-top.png; ./ocr out/02-top.png | cut -d'(' -f1 | tr '\n' '|'
ocrtap "Done" || ocrtap "Apply"; sleep 2; screencapture -x out/03-after.png; key 'keystroke "w" using command down'; sleep 2; se 'set frontmost to true'
A="700 86"; open_() { key 'keystroke "l" using command down'; sleep 1; }
esc() { key 'key code 53'; sleep 0.7; }
where() { echo "SAY where $1 | $(./ax "$pid" dump | grep -E 'address-display' | cut -c1-140 | tr '\n' ' ') $(./ax "$pid" state | grep -iE 'Window|SELECTED|FOCUSED' | tr '\n' ' ' | cut -c1-260)"; }
move_() { key 'keystroke "t" using command down'; sleep 1.5; key 'keystroke "127.0.0.1:8810/move"'; key 'key code 36'; sleep 2.5; open_; }
page red; snap 10-rest; open_; snap 11-open; ./ax "$pid" dump | grep -iE "Address and search|Command Palette" | cut -c1-170 | head; key 'keystroke "exa"'; sleep 1; snap 12-typed; esc; snap 13-escape1; esc; snap 14-escape2
echo "--- untouched while the page moves"; move_; snap 20-before; sleep 6; snap 21-moved; esc; where "one escape closes it"; snap 22-closed
echo "--- Return after the move"; move_; sleep 6.5; key 'key code 36'; sleep 2; where "return stays on green"; snap 23-return
echo "--- caret in the address while the page moves"; move_; key 'key code 124'; sleep 0.3; sleep 6; snap 24-caret-moved; key 'keystroke "z" using command down'; sleep 0.8; snap 25-undo; esc; esc; sleep 0.5; where "closed"
echo "--- draft while the page moves"; move_; key 'keystroke "draft"'; sleep 0.8; snap 26-draft; sleep 6; snap 27-draft-moved; esc; snap 28-escape-gives-green; esc; where "closed"
echo "--- open list while the page moves"; move_; key 'key code 125'; sleep 0.5; key 'key code 125'; sleep 0.5; snap 29-list; sleep 6; snap 30-list-moved; esc; snap 31-escape; esc; where "closed"
echo "--- tab changes mid-edit"; open_; key 'key code 48 using control down'; sleep 1.5; snap 32-other-tab; where "other tab"; esc; esc
echo "--- narrow"; for w in 720 900 1200; do se "set size of window 1 to {$w, 760}"; WW=$w; sleep 1.5; open_; key 'keystroke "ne"'; sleep 1.2; snap 40-narrow-$w; esc; esc; done
ps -p $pid | tail -1; kill $pid; ls out
