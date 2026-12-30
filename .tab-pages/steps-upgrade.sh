: > web.log; python3 "$here/server.py" web.log & sleep 1
gone() { for _ in $(seq 150); do kill -0 "$pid" 2>/dev/null || { echo "  quit"; pid=; return; }; sleep 0.1; done; echo "  STILL RUNNING"; }
shows() { ./ax "$pid" state >/dev/null; sleep 1; echo "SHOWS $VERSION $name $1: $(./ax "$pid" dump | grep -oE "Page [a-z]+[0-9]+|Entries [0-9]+[a-z ]*" | sort | uniq -c | tr '\n' ';')"; echo "  windows $(osascript -e 'tell application "System Events" to get name of windows of (first process whose unix id is '"$pid"')' 2>&1)"; echo "  asked $(tr '\n' ' ' < web.log | sed 's/asked //g')"; : > web.log; }
open_tab() { key 'keystroke "t" using command down'; sleep 2; key "keystroke \"127.0.0.1:8123/$1/1\""; key 'key code 36'; sleep 4; ./ax "$pid" state > /dev/null; sleep 1; }
next() { click "Next page"; sleep 2; ./ax "$pid" state >/dev/null; }
back() { key 'keystroke "[" using command down'; sleep 3; }
rclick() { at=$(./ax "$pid" find "$1" | sed -n "${2:-1}p"); [ -z "$at" ] && { echo "MISSING $1"; return; }; ./pointer right $at; sleep 2; }
start() { launch "$1"; open_tab a; next; next; open_tab b; open_tab c; shows opened; }
files() { echo "FILES $1"; find "$HOME/Library/Application Support/Crest" -name "*.webarchive-state" | wc -l; find "$HOME/Library/Application Support/Crest" -type d -ipath "*histor*" | head -5; find "$HOME/Library/Application Support/Crest" -type f -ipath "*histor*" | wc -l; }
quit() { key 'keystroke "q" using command down'; gone; }
use before; start back; next; shows "c on"; quit; files "today's app quit"
use after; KEEP=1 launch back; shows updated; quit; files "new app quit"
use before; KEEP=1 launch back; shows older; click "Page a3"; sleep 3; shows older-a; back; shows older-a-back; next; next; shows older-a-on; shot older; quit; files "older app quit"
use after; KEEP=1 launch back; shows updated-again; files "new app again"; click "Page a5"; sleep 4; shows a; for n in 1 2 3; do back; shows "a-back-$n"; done; shot again
click "Page c2"; sleep 4; shows c; back; shows c-back; key 'keystroke "]" using command down'; sleep 3; shows c-forward; quit; files "end"
