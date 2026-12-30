frame() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get {position, size} of window ${1:-1}" | tr -d ','; }
# spot kind x% y% of the front window
spot() { read -r x y w h <<< "$(frame)"; ./pointer $1 $((x + w * $2 / 100)) $((y + h * $3 / 100)); sleep 2; }
links() { key 'keystroke "t" using command down'; sleep 3; key 'keystroke "127.0.0.1:8810/links"'; sleep 1; key 'key code 36'; sleep 6; }
windows() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get {name, position, size} of windows"; }
rowlike() { row "$(./ax "$pid" menu | sed -n 's/^  \[on \] \(.*\) | .*/\1/p' | grep "^$1" | head -1)"; }
hover() { at=$(./ax "$pid" item "$1" | head -1); [ -z "$at" ] && { echo "MISSING row $1"; return; }; ./pointer click $at; sleep 2; }
L="65 13"; P="50 32"; F="65 52"; M="65 72"; B="65 92"
launch link; links; shot page; spot right $L; menu link; shot link-menu; row "Open Link in New Tab"; sleep 3; state newtab; shot newtab
launch peek; links; spot right $L; row "Open Link in Peek"; sleep 5; shot peek; spot right 55 30; menu in-peek; shot in-peek-menu; row "Open Link in New Quick Window"; sleep 6; windows; shot from-peek
launch split; links; spot right $L; row "Open Link in Split View"; sleep 5; state split; shot split
launch space; links; spot right $L; hover "Open Link in"; menu spaces; shot spaces; row "Personal"; sleep 6; windows; state quick; shot space-quick
launch search; links; spot click $P; ./pointer double $(read -r x y w h <<< "$(frame)"; echo $((x + w * 45 / 100)) $((y + h * 32 / 100))); sleep 1; spot right 45 32; menu selected; shot selected; rowlike "Search with"; sleep 6; state searched; shot searched
launch block; links; spot right $B; menu blank; shot blank; row "Block Element"; sleep 4; shot blocking
launch field; links; spot click $F; spot right $F; menu field; shot field; key 'key code 53'; sleep 1; spot right $M; menu mail; shot mail
launch quick; key 'keystroke "n" using {command down, option down, shift down}'; sleep 4; key 'keystroke "127.0.0.1:8810/links"'; sleep 1; key 'key code 36'; sleep 6; spot right 50 18; menu quick; shot quick; row "Open Link in New Quick Window"; sleep 6; windows; shot quick-two
key 'keystroke "w" using command down'; sleep 2; windows
launch quick-alone; key 'keystroke "n" using {command down, option down, shift down}'; sleep 4; key 'keystroke "127.0.0.1:8810/links"'; sleep 1; key 'key code 36'; sleep 6; ./pointer click $(read -r x y w h <<< "$(frame 2)"; echo $((x + 14)) $((y + 14))); sleep 3; windows; shot alone; spot right 50 18; menu alone; row "Open Link in New Quick Window"; sleep 6; windows; shot alone-two
launch private; key 'keystroke "n" using {command down, shift down}'; sleep 5; key 'keystroke "127.0.0.1:8810/links"'; sleep 1; key 'key code 36'; sleep 6; spot right $L; menu private; shot private; row "Open Link in Split View"; sleep 5; state private-split; shot private-split
launch pinned; links; at=$(./ax "$pid" find links | tail -1); ./pointer right $at; sleep 2; row "Pin Tab"; sleep 2; spot right $L; menu pinned; shot pinned; row "Open Link in Split View"; sleep 5; state pinned-split; shot pinned-split
