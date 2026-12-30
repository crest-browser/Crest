front() { read -r x y w h <<< "$(osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get {position, size} of window 1" | tr -d ',')"; }
at() { front; ./pointer "${3:-click}" $((x + w * $1 / 100)) $((y + h * $2 / 100)); sleep 2; }
windows() { echo "WINDOWS $VERSION $1"; osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get {name, size} of windows"; }
look() { windows "$1"; shot "$1"; state "$1"; }
address() { key "keystroke \"http://127.0.0.1:8810$1\""; sleep 1; key 'key code 36'; sleep 5; }
quick() { key 'keystroke "n" using {command down, option down, shift down}'; sleep 4; [ -n "${1:-}" ] && address "$1"; }
tab() { key 'keystroke "t" using command down'; sleep 3; address "$1"; }
W() { key 'keystroke "w" using command down'; sleep 3; }
archive() { ./ax "$pid" bar | grep -i archive | head -3; for m in "View" "Library" "History" "Window" "Go"; do ./ax "$pid" press "$m > Show Archive" | grep pressed && break; done; sleep 3; look "$1"; }
SHOWCASE=1
#launch close; quick /green; look close-open; W; look close-closed; archive close-archive
#launch keep; quick /green; key 'keystroke "o" using command down'; sleep 4; look keep-kept
#launch empty; quick; look empty-open; W; look empty-closed; quick; key 'key code 53'; sleep 2; key 'keystroke "o" using command down'; sleep 3; look empty-kept
launch popup; tab /links; at 65 65; sleep 3; look popup-open; click "close me"; sleep 2; ./ax "$pid" find "close me" | grep -q . && { echo "SECOND CLICK"; click "close me"; }; sleep 3; look popup-self-closed
#launch peek; tab /links; at 65 20 peek; sleep 3; look peek-open; key 'key code 53'; sleep 3; look peek-closed; at 65 45 peek; sleep 3; look peek-again; key 'keystroke "o" using command down'; sleep 4; look peek-kept
#launch over; tab /links; at 65 20 peek; sleep 3; W; look over-first-close; W; look over-second-close
#launch alone; quick /links; ./ax "$pid" press "Window > Personal" >/dev/null; windows alone; at 50 30 right; sleep 1; menu alone; row "Open Link in New Quick Window"; sleep 3; look alone-beside
#key 'key code 53'; launch nomain; W; W; W; windows nomain-closed; quick /links; look nomain-quick; at 50 30 right; sleep 1; row "Open Link in New Quick Window"; sleep 4; look nomain-second; key 'keystroke "o" using command down'; sleep 5; look nomain-kept
