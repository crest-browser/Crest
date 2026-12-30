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
for end in quit kill; do
use before; start "up$end"; click "Page a3"; sleep 3; files "old app open"; quit; files "old app quit"
use after; KEEP=1 launch "up$end"; shows first-new; files "new app, first launch"; shot "$end-first"
[ $end = kill ] && { kill -9 "$pid"; gone; KEEP=1 launch "up$end"; shot "$end-second"; shows second-new; }
click "Page a3"; sleep 4; shows a; back; shows a-back; back; shows a-back-2; shot "$end-back"
click "Page c1"; sleep 3; shows c; quit; KEEP=1 launch "up$end"; shows again; click "Page a1"; sleep 3; shows a-again; key 'keystroke "]" using command down'; sleep 3; shows a-forward
quit; files "new app quit"
done
