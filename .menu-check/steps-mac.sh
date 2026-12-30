site() { echo "$*" > /tmp/menu/site; sleep 1; }
tab() { key 'keystroke "t" using command down'; sleep 3; key "keystroke \"http://127.0.0.1:8124/$1\""; sleep 1; key 'key code 36'; sleep 4; }
write() { read -r x y w h <<< "$(osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get {position, size} of window 1" | tr -d ',')"; ./pointer click $((x + w * 65 / 100)) $((y + h * 40 / 100)); key 'keystroke "ab"'; sleep 2; }
look() { ./ax "$pid" state > now.txt; echo "LOOK $VERSION | $1 | shown: $(grep -m1 "^ *Window" now.txt | sed 's/^ *Window *//;s/ *$//') | $(grep -oE "(Leave this page\?|Stay on Page|Leave Page)" now.txt | sort -u | tr '\n' ',') | rows: $(./ax "$pid" dump | grep -oE "(leave|one|two|three)\|*[^(]*\([0-9., -]+" | cut -c1-60 | sort -u | tr '\n' ';')"; shot "$2"; }
move() { at=$(./ax "$pid" find "$1" | awk '$1 < 500' | head -1); [ -z "$at" ] && { echo "MISSING tab $1"; return; }; for i in 1 2 3; do ./pointer right $at; sleep 2; [ -n "$(./ax "$pid" item "Move to Space" | head -1)" ] && break; key 'key code 53'; sleep 1; done; row "Move to Space"; sleep 1; row "$2"; sleep 2; }
space() { key "keystroke \"$1\" using control down"; sleep 3; }
site up; EXTRA=CREST_SHOWCASE_SESSION=1 launch g; tab one; tab two; ./ax "$pid" dump | grep -iE "personal|work|two" | head -20
site mark plain; move two Personal; look "moved a plain tab" plain; click Personal; sleep 3; look "in Personal" plain-there; click two; sleep 3; look "shown there" plain-shown; click Work; sleep 3
site mark unsaved; tab leave; write; move leave Personal; look "moved a tab with unsaved text" asks; click "Stay on Page"; sleep 2; look "Stay on Page" stays
site mark again; move leave Personal; look "moved again" asks-again; click "Leave Page"; sleep 3; look "Leave Page" leaves; click Personal; sleep 3; look "in Personal" there; click Work; sleep 3
site mark background; tab leave; write; tab three; move leave Personal; look "moved from the background" background; click "Leave Page"; sleep 3; look "Leave Page" background-left
click Work; sleep 3; shot in-work; site mark drag; tab leave; write; from=$(./ax "$pid" find leave | awk '$1 < 500' | head -1); to=$(./ax "$pid" find Personal | tail -1); echo "drag $from to $to"; ./pointer hold $from $to; sleep 2; shot dragging; ./pointer release $to; sleep 3; look "dragged onto Personal" dragged; click "Stay on Page"; sleep 2; look "dragged, Stay" dragged-stays; ./pointer hold $from $to; sleep 2; ./pointer release $to; sleep 3; look "dragged again" dragged-again; click "Leave Page"; sleep 3; look "Leave Page" dragged-left; click Personal; sleep 3; look "in Personal" dragged-there
ls ~/Library/Logs/DiagnosticReports 2>/dev/null | grep -i crest

click Work; sleep 3; site mark drag plain; tab three; from=$(./ax "$pid" find three | awk '$1 < 500' | head -1); to=$(./ax "$pid" find Personal | tail -1); ./pointer hold $from $to; sleep 2; ./pointer release $to; sleep 3; look "dragged a plain tab" dragged-plain
