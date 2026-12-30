swiftc -o keys "$here/keys.swift"
site() { echo "$*" > /tmp/menu/site; sleep 1; }
tab() { key 'keystroke "t" using command down'; sleep 3; key "keystroke \"http://127.0.0.1:8124/$1\""; sleep 1; key 'key code 36'; sleep 4; }
say() { ./ax "$pid" state > now.txt; echo "LIST $VERSION | $1 | shown: $(grep -m1 "^ *Window" now.txt | sed 's/^ *Window *//;s/ *$//') | list: $(grep -E "Button .*, [0-9] of [0-9]" now.txt | sed -E 's/^ *Button *//;s/ of [0-9]//;s/ +SELECTED.*/ */' | tr '\n' ';')"; }
k() { ./keys "$@"; sleep 0.6; }
front() { key 'key code 123'; sleep 1; }
tabs() { for t in "$@"; do tab "$t"; done; }
site up; launch g; tabs one two three four; front; say start; state start; ./ax "$pid" dump | head -80
k +ctrl tab -ctrl; say "quick Ctrl+Tab"; shot quick
k +ctrl tab 500; say "Ctrl+Tab held"; shot held; k ctrl tab; say "Tab"; k ctrl +shift tab -shift; say "Shift+Tab"
k ctrl right; say Right; k ctrl left; say Left; k ctrl 4; say 4; k ctrl 9; say 9; k ctrl a; say "a (page must not get it)"; k ctrl escape; say Escape; k ctrl -ctrl; say "Ctrl let go"
k +ctrl +shift tab 500; say "Ctrl+Shift+Tab held"; k ctrl -shift; say "Shift let go"; k ctrl -ctrl; say "Ctrl let go"
k +ctrl tab 500; k ctrl 1; k ctrl return; say "1, Return keeps"; k ctrl -ctrl
k +ctrl tab 500; k ctrl w; say "held, W"; shot closed; k ctrl 1; k ctrl w; say "1, W closes the shown tab"; shot closed-shown; k ctrl tab; say Tab; k ctrl -ctrl; say "Ctrl let go"; shot after
tabs five six; k +ctrl tab 500; say "held again"
at=$(./ax "$pid" dump | grep -E "AXButton.*, 3 of" | grep -oE "\([-0-9., ]+\)" | tr -d '(),'); read -r x y w h <<< "$at"; echo "card at $at"
[ -n "${h:-}" ] && { ./pointer move ${x%.*} ${y%.*}; ./pointer move $((${x%.*} + ${w%.*} / 2)) $((${y%.*} + ${h%.*} / 2)); sleep 1; say "pointer over the third"; shot pointer; ./pointer click $((${x%.*} + ${w%.*} / 2)) $((${y%.*} + ${h%.*} / 2)); sleep 1; say "click it"; }
k ctrl -ctrl; say "Ctrl let go"
k +ctrl tab 500; read -r x y w h <<< "$(osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get {position, size} of window 1" | tr -d ',')"; ./pointer click $((x + w - 60)) $((y + h - 60)); sleep 1; say "click outside"; k ctrl -ctrl; say "Ctrl let go"
tab leave; ./pointer click $((x + w * 65 / 100)) $((y + h * 40 / 100)); key 'keystroke "ab"'; sleep 2; tab seven
k +ctrl tab 500; say "held, unsaved text next"; k ctrl w; sleep 1; say "W asks"; shot asks; click "Leave Page"; sleep 1; say "Leave Page"; shot left; k ctrl tab; say "Tab"; k ctrl -ctrl; say "Ctrl let go"
tab leave; ./pointer click $((x + w * 65 / 100)) $((y + h * 40 / 100)); key 'keystroke "ab"'; sleep 2; tab eight
k +ctrl tab 500; k ctrl w; sleep 1; k ctrl -ctrl; say "W asks, Ctrl let go"; key 'key code 53'; sleep 2; say "Escape keeps the tab"; shot kept
key 'keystroke "n" using command down'; sleep 3; say "new window"; k +ctrl tab 500; say "held in a new window"; k ctrl -ctrl
key 'keystroke "w" using {command down, shift down}'; sleep 3; k +ctrl tab 500; say "first window, held"; key 'key code 48 using command down'; sleep 1; say "another app in front"; k ctrl -ctrl; say end
./ax "$pid" state | head -40; ls ~/Library/Logs/DiagnosticReports 2>/dev/null | grep -i crest
