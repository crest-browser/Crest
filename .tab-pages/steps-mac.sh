: > web.log; python3 "$here/server.py" web.log & sleep 1
gone() { for _ in $(seq 150); do kill -0 "$pid" 2>/dev/null || { echo "  quit"; pid=; return; }; sleep 0.1; done; echo "  STILL RUNNING"; }
shows() { ./ax "$pid" state >/dev/null; sleep 1; echo "SHOWS $VERSION $name $1: $(./ax "$pid" dump | grep -oE "Page [a-z]+[0-9]+|Entries [0-9]+[a-z ]*" | sort | uniq -c | tr '\n' ';')"; echo "  windows $(osascript -e 'tell application "System Events" to get name of windows of (first process whose unix id is '"$pid"')' 2>&1)"; echo "  asked $(tr '\n' ' ' < web.log | sed 's/asked //g')"; : > web.log; }
open_tab() { key 'keystroke "t" using command down'; sleep 2; key "keystroke \"127.0.0.1:8123/$1/1\""; key 'key code 36'; sleep 4; ./ax "$pid" state > /dev/null; sleep 1; }
next() { click "Next page"; sleep 2; ./ax "$pid" state >/dev/null; }
back() { key 'keystroke "[" using command down'; sleep 3; }
rclick() { at=$(./ax "$pid" find "$1" | sed -n "${2:-1}p"); [ -z "$at" ] && { echo "MISSING $1"; return; }; ./pointer right $at; sleep 2; }
start() { launch "$1"; open_tab a; next; next; open_tab b; open_tab c; shows opened; }
again() { click "$1"; sleep 1; }
start copies; click "Page a3"; sleep 2; key 'key code 119'; sleep 2; shot scrolled; click "Page c1"; sleep 2; rclick "Page a3"; menu tab; row "Duplicate"; sleep 4; shows copy; shot copy; back; shows copy-back
click "Page c1"; sleep 2; rclick "Page b1"; row "Unload"; sleep 3; shows b-unloaded; shot unloaded; click "Page b1"; sleep 4; shows b-again
start killed; click "Page a3"; sleep 2; next; sleep 3; kill -9 "$pid"; gone; KEEP=1 launch killed; shot question; key 'key code 36'; sleep 12; shot killed; shows relaunched; click "Page a4"; sleep 4; shows a; back; shows a-back
