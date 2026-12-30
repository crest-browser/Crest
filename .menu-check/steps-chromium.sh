frame() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get {position, size} of window ${1:-1}" | tr -d ','; }
# spot kind x% y% of the front window
spot() { read -r x y w h <<< "$(frame)"; ./pointer $1 $((x + w * $2 / 100)) $((y + h * $3 / 100)); sleep 2; }
links() { key 'keystroke "t" using command down'; sleep 3; key 'keystroke "127.0.0.1:8810/links"'; sleep 1; key 'key code 36'; sleep 6; }
windows() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get {name, position, size} of windows"; }
rowlike() { row "$(./ax "$pid" menu | sed -n 's/^  \[on \] \(.*\) | .*/\1/p' | grep "^$1" | head -1)"; }
hover() { at=$(./ax "$pid" item "$1" | head -1); [ -z "$at" ] && { echo "MISSING row $1"; return; }; ./pointer click $at; sleep 2; }
L="65 13"; P="50 32"; F="65 52"; M="65 72"; B="65 92"
launch search; links; spot right $M; menu mail; rowlike "Search with"; sleep 6; state searched; shot searched
launch block; links; spot right $L; row "Block Element"; sleep 4; state blocking; shot blocking
launch quick-alone; key 'keystroke "n" using {command down, option down, shift down}'; sleep 4; key 'keystroke "127.0.0.1:8810/links"'; sleep 1; key 'key code 36'; sleep 6; ./pointer click $(read -r x y w h <<< "$(frame 2)"; echo $((x + 14)) $((y + 14))); sleep 3; ./pointer click $(read -r x y w h <<< "$(frame 1)"; echo $((x + 14)) $((y + 14))); sleep 3; windows; shot alone; spot right 50 18; menu alone; row "Open Link in New Quick Window"; sleep 6; windows; shot alone-two
