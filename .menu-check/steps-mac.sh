at() { read -r x y w h <<< "$(osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get {position, size} of window 1" | tr -d ',')"; ./pointer click $((x + w * 65 / 100)) $((y + h * $1 / 100)); sleep 1; }
site() { echo "$*" > /tmp/menu/site; sleep 1; }
go() { key 'keystroke "l" using command down'; sleep 1; key "keystroke \"http://$1\""; sleep 1; key 'key code 36'; sleep 5; }
begin() { site "mark $VERSION $1"; key 'keystroke "t" using command down'; sleep 3; key 'keystroke "http://127.0.0.1:8810/leave"'; sleep 1; key 'key code 36'; sleep 5; at 30; key 'keystroke "ab"'; sleep 1; site "leave $VERSION $1"; }
end() { shot "$1"; state "$1"; key 'key code 53'; sleep 2; shot "$1-escape"; }
launch u
begin same-address; go 127.0.0.1:8810/green; end same-address
begin other-address; go localhost:8811/green; end other-address
begin same-link; at 68; sleep 3; end same-link
begin other-link; at 90; sleep 3; end other-link
begin reload; key 'keystroke "r" using command down'; sleep 4; end reload
begin close-tab; key 'keystroke "w" using command down'; sleep 4; end close-tab
begin close-window; key 'keystroke "w" using {command down, shift down}'; sleep 4; end close-window
