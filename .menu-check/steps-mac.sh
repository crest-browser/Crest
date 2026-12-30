send() { read -r x y w h <<< "$(osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get {position, size} of window 1" | tr -d ',')"; echo "window $x $y $w $h"; ./pointer click $((x + w * 65 / 100)) $((y + h * 75 / 100)); sleep 2; }
site() { echo "$*" > /tmp/menu/site; sleep 1; }
go() { key 'keystroke "l" using command down'; sleep 1; key "keystroke \"http://127.0.0.1:8124/$1\""; sleep 1; key 'key code 36'; sleep 5; }
tab() { key 'keystroke "t" using command down'; sleep 3; key "keystroke \"http://127.0.0.1:8124/$1\""; sleep 1; key 'key code 36'; sleep 5; }
r() { site "mark $VERSION $1"; key "keystroke \"r\" using $2"; sleep 5; }
m() { site "mark $VERSION $1"; }
again() { key 'keystroke "r" using command down'; sleep 4; }
two() { again; key 'keystroke "r" using command down'; sleep 3; }
site up; launch g; tab form; send; sleep 3
m "Twice, look"; two; shot twice; state twice
m "Then Send Again"; click "Send Again"; sleep 4; shot twice-sent; state twice-sent
m "Twice, Return keeps"; two; key 'key code 36'; sleep 3; shot twice-return; state twice-return
m "Once more, Return"; key 'key code 36'; sleep 2; shot second-return
m "Four times, Escape"; two; two; key 'key code 53'; sleep 3; shot four-escape; key 'key code 53'; sleep 2
m "Fast twice, Send Again"; osascript -e "tell application \"System Events\"" -e 'keystroke "r" using command down' -e 'delay 0.15' -e 'keystroke "r" using command down' -e 'end tell'; sleep 4; shot fast; click "Send Again"; sleep 4; shot fast-sent; state fast-sent
m "Reload after it all, Send Again"; again; click "Send Again"; sleep 4; shot last-sent
m "Reload button twice"; click reload-control; sleep 2; click reload-control; sleep 2; shot button-twice; click "Send Again"; sleep 4; shot button-sent
