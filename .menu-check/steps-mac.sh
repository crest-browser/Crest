send() { read -r x y w h <<< "$(osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get {position, size} of window 1" | tr -d ',')"; echo "window $x $y $w $h"; ./pointer click $((x + w * 65 / 100)) $((y + h * 75 / 100)); sleep 2; }
site() { echo "$*" > /tmp/menu/site; sleep 1; }
go() { key 'keystroke "l" using command down'; sleep 1; key "keystroke \"http://127.0.0.1:8124/$1\""; sleep 1; key 'key code 36'; sleep 5; }
tab() { key 'keystroke "t" using command down'; sleep 3; key "keystroke \"http://127.0.0.1:8124/$1\""; sleep 1; key 'key code 36'; sleep 5; }
r() { site "mark $VERSION $1"; key "keystroke \"r\" using $2"; sleep 5; }
m() { site "mark $VERSION $1"; }
again() { key 'keystroke "r" using command down'; sleep 4; }
site up; launch g; tab form; send; sleep 3
m "Reload, then Return"; again; shot g-question; state question; key 'key code 36'; sleep 3; shot g-stayed; state stayed
m "Reload, then Space, then Escape"; again; key 'key code 49'; sleep 2; shot g-space; key 'key code 53'; sleep 3; shot g-escape
m "Reload, then Tab, Space"; again; key 'key code 48'; sleep 1; shot g-tab; key 'key code 53'; sleep 2
m "Reload, then Send Again"; again; click "Send Again"; sleep 4; shot g-sent
m "Reload from Origin, then Escape"; key 'keystroke "r" using {command down, shift down}'; sleep 4; key 'key code 53'; sleep 3
m "Reload button, then Cancel"; click reload-control; sleep 3; click Cancel; sleep 3
m "Another page, Back"; go other; key 'keystroke "[" using command down'; sleep 5; shot g-back; state back
m "Escape after Back"; key 'key code 53'; sleep 3; shot g-back-stayed; state back-stayed
m "A plain page reloads without asking"; go other; again; shot g-plain
m "Question open, close the tab"; tab form; send; sleep 3; again; key 'keystroke "w" using command down'; sleep 3; shot g-closed; key 'key code 53'; sleep 2; state closed
m "Quit and open again"; tab form; send; sleep 8; key 'keystroke "q" using command down'; sleep 6; KEEP=1; launch g; shot g-restored; state restored; KEEP=
m "Reload there"; again; shot g-restored-reload
m "Back there"; key 'keystroke "[" using command down'; sleep 5; shot g-restored-back
m "Send from there, Reload, Return"; send; sleep 3; again; key 'key code 36'; sleep 3; shot g-restored-sent
site up; launch h; tab form; site down; send; sleep 3; site up; r "form sent while down, Command-R" "command down"; shot h-after
