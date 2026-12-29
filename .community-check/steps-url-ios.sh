[ -n "${server:-}" ] || { python3 "$here/server.py" >> web.log 2>&1 & server=$!; sleep 2; }
see() { echo "STATE $VERSION $kind $1"; ./ax "$sim" state | head -${2:-26}; xcrun simctl io "$id" screenshot "out/$kind-$1.png" >/dev/null 2>&1; }
at() { ./ax "$sim" find "$1" | head -1; }
type_() { osascript -e 'tell application "Simulator" to activate' -e 'delay 0.4' -e 'tell application "System Events" to keystroke "a" using command down' -e "tell application \"System Events\" to keystroke \"$1\"" 2>&1; sleep 1; }
enter() { osascript -e 'tell application "System Events" to key code 36'; sleep 2; }
see 1-start 60; ./ax "$sim" dump | cut -c1-140 | head -50
if [ $kind = iPhone ]; then pin="812 287"; else pin="840 316"; fi
[ -n "$(at Apple)" ] && pin=$(at Apple)
edit() { ./pointer press $pin 1100; sleep 2; see "$1-menu"; click "Edit Tab"; sleep 1; see "$1-edit"; click "Edit URL…"; sleep 2; }
edit 2; see 3-field; type_ "127.0.0.1:8810/green"; see 4-typed; enter; see 5-saved
edit 6; see 7-again; type_ "new meeting"; enter; xcrun simctl io "$id" screenshot "out/$kind-8-refused.png" >/dev/null 2>&1; see 9-after-refused
./pointer click $pin; sleep 7; see 10-opened
