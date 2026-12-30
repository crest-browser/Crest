frame() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get {position, size} of window ${1:-1}" | tr -d ','; }
# spot kind x% y% of the front window
spot() { read -r x y w h <<< "$(frame)"; ./pointer $1 $((x + w * $2 / 100)) $((y + h * $3 / 100)); sleep 2; }
links() { key 'keystroke "t" using command down'; sleep 3; key 'keystroke "127.0.0.1:8810/links"'; sleep 1; key 'key code 36'; sleep 6; }
windows() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get {name, position, size} of windows"; }
rowlike() { row "$(./ax "$pid" menu | sed -n 's/^  \[on \] \(.*\) | .*/\1/p' | grep "^$1" | head -1)"; }
hover() { at=$(./ax "$pid" item "$1" | head -1); [ -z "$at" ] && { echo "MISSING row $1"; return; }; ./pointer click $at; sleep 2; }
L="65 13"; P="50 32"; F="65 52"; M="65 72"; B="65 92"
launch link; links; spot right $L; menu link; shot link-menu; row "Open Link in New Tab"; sleep 3; state newtab
launch peek; links; spot right $L; row "Open Link in Peek"; sleep 5; spot right 55 30; menu in-peek; shot in-peek-menu; row "Open Link in New Quick Window"; sleep 6; windows
launch split; links; spot right $L; row "Open Link in Split View"; sleep 5; state split; shot split
launch space; links; spot right $L; hover "Open Link in"; menu spaces; row "Personal"; sleep 6; windows; state quick
launch search; links; ./pointer double $(read -r x y w h <<< "$(frame)"; echo $((x + w * 35 / 100)) $((y + h * 34 / 100))); sleep 1; spot right 35 34; menu selected; rowlike "Search with"; sleep 6; state searched
launch block; links; spot right $B; menu blank; row "Block Element"; sleep 4; shot blocking
launch field; links; spot click $F; spot right $F; menu field; key 'key code 53'; sleep 1; spot right $M; menu mail
