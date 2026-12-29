[ -n "${server:-}" ] || { python3 "$here/server.py" >> web.log 2>&1 & server=$!; sleep 2; }
see() { echo "STATE $VERSION $kind $1"; ./ax "$sim" state | grep -vE "Volume|Sleep|Home|Rotate|Save Screen|StaticText i(Phone|OS|Pad)|Action|Capture" | head -${2:-26}; xcrun simctl io "$id" screenshot "out/$kind-$1.png" >/dev/null 2>&1; }
at() { ./ax "$sim" find "$1" | head -1; }
keys() { osascript -e 'tell application "Simulator" to activate' -e 'delay 0.5' -e "tell application \"System Events\" to tell process \"Simulator\" to $1" 2>&1; sleep 1; }
type_() { keys 'keystroke "a" using command down'; keys "keystroke \"$1\""; }
if [ $kind = iPhone ]; then pin="812 287"; field="$((759+225)) $((138+162))"; else pin="840 316"; field="$(python3 -c 'print(815+249*.7627, 151+228*.7627)')"; fi
edit() { ./pointer press $pin 1100; sleep 2; click "Edit Tab"; sleep 1; see "$1-edit"; click "Edit URL…"; sleep 2; }
see 1-start; ./ax "$sim" state >/dev/null
edit 2; see 3-field; echo "--- typing without touching the field"; type_ "127.0.0.1:8810/green"; see 4-untouched
echo "--- after a tap in it"; ./pointer click $field; sleep 1.5; see 5-tapped; type_ "127.0.0.1:8810/green"; see 6-typed; keys 'key code 36'; sleep 1; see 7-saved
edit 8; see 9-again; ./pointer click $field; sleep 1; type_ "new meeting"; see 10-search; keys 'key code 36'; xcrun simctl io "$id" screenshot "out/$kind-11-refused.png" >/dev/null 2>&1; see 12-after-refused
./pointer click $pin; sleep 7; see 13-opened; grep -a -c green web.log
