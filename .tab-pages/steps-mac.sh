: > web.log; python3 "$here/server.py" web.log & sleep 1
gone() { for _ in $(seq 150); do kill -0 "$pid" 2>/dev/null || { echo "  quit"; pid=; return; }; sleep 0.1; done; echo "  STILL RUNNING"; }
shows() { ./ax "$pid" state >/dev/null; sleep 1; echo "SHOWS $VERSION $name $1: $(./ax "$pid" dump | grep -oE "Page [a-z]+[0-9]+|Entries [0-9]+[a-z ]*" | sort | uniq -c | tr '\n' ';')"; echo "  windows $(osascript -e 'tell application "System Events" to get name of windows of (first process whose unix id is '"$pid"')' 2>&1)"; echo "  asked $(tr '\n' ' ' < web.log | sed 's/asked //g')"; : > web.log; }
open_tab() { key 'keystroke "t" using command down'; sleep 2; key "keystroke \"127.0.0.1:8123/$1/1\""; key 'key code 36'; sleep 4; ./ax "$pid" state > /dev/null; sleep 1; }
next() { click "Next page"; sleep 2; ./ax "$pid" state >/dev/null; }
back() { key 'keystroke "[" using command down'; sleep 3; }
rclick() { at=$(./ax "$pid" find "$1" | sed -n "${2:-1}p"); [ -z "$at" ] && { echo "MISSING $1"; return; }; ./pointer right $at; sleep 2; }
start() { launch "$1"; open_tab a; next; next; open_tab b; open_tab c; shows opened; }
case "${ONLY:-all}" in
all)
start hist; click "Page a3"; sleep 3; shows a-again; back; shows a-back; shot back
rclick "Page a2"; menu row; row "Duplicate Tab"; sleep 4; shows copy; back; shows copy-back; shot copy
rclick "Page c1"; row "Unload Tab"; sleep 2; click "Page c1"; sleep 4; shows unloaded-again
click "Page b1"; sleep 2; next; rclick "Page b2"; row "Unload Tab"; sleep 3; shows b-unloaded; shot unloaded; click "Page b2"; sleep 4; shows b-again; back; shows b-back
start links; ./ax "$pid" state >/dev/null; at=$(./ax "$pid" find "Next page" | head -1); ./pointer right $at; sleep 2; menu link; shot link-menu; row "Open Link in Split View"; sleep 4; shows split; shot split
start closing; key 'keystroke "w" using command down'; sleep 3; shows closed; key 'keystroke "t" using {command down, shift down}'; sleep 4; shows reopened; click "Page a3"; sleep 3; key 'keystroke "w" using command down'; sleep 3; key 'keystroke "t" using {command down, shift down}'; sleep 4; shows a-reopened; back; shows a-reopened-back
start quit; click "Page a3"; sleep 2; key 'keystroke "q" using command down'; gone; KEEP=1 launch quit; shows relaunched; shot relaunched; click "Page a3"; sleep 4; shows a; back; shows a-back
start killed; click "Page a3"; sleep 2; next; sleep 2; kill -9 "$pid"; gone; KEEP=1 launch killed; shot killed; shows relaunched; click "Page a4"; sleep 4; shows a; back; shows a-back
;;
esac
