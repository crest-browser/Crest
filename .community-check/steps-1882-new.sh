# Open Page in Private Window goes to the Private window used last; numbers agree after a second Space.
screen() { screencapture -x "out/$1.png"; }
sys() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to $1" 2>&1; }
windows() { echo "WINDOWS $VERSION $1"; sys 'get {name, value of attribute "AXMinimized", position} of every window'; echo "  in front: $(sys 'get name of (first window whose value of attribute "AXMain" is true)')"; }
go() { key 'keystroke "l" using command down'; sleep 1; key "keystroke \"127.0.0.1:8810/$1\""; sleep 0.5; key 'key code 36'; sleep 6; }
reads() { ./ax "$pid" state > /dev/null; sleep 1; echo "READ $VERSION $1: $(./ax "$pid" state | grep -oE "Signed (in|out)" | sort | uniq -c | tr '\n' ' ')"; }
command_() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid)" -e 'repeat with m in menu bar items of menu bar 1' -e "if exists menu item \"$1\" of menu 1 of m then" -e "click menu item \"$1\" of menu 1 of m" -e 'return "chose it in " & name of m' -e 'end if' -e 'end repeat' -e 'return "NOT IN A MENU"' -e 'end tell' 2>&1; }
raise() { se 'set frontmost to true' > /dev/null; sys "perform action \"AXRaise\" of (first window whose name is \"$1\")"; sleep 2; }
private() { key 'keystroke "n" using {command down, shift down}'; sleep 5; }
send() { raise "$home"; command_ "Open Page in Private Window"; sleep 7; windows "$1"; screen "$2"; }
launch private; go who; home=$(sys 'get name of window 1'); echo "normal window: $home"; windows start
echo "--- none open"; send "sent with none open" 1-none-open
go signin; reads "first Private window signs in"; first=$(sys 'get name of (first window whose value of attribute "AXMain" is true)'); echo "first is named $first"
echo "--- one open"; send "sent with one open" 2-one-open; reads "one open"
echo "--- two open, second used last"; private; windows "asked for a second"; screen 3-cascade; go who; second=$(sys 'get name of (first window whose value of attribute "AXMain" is true)'); echo "second is named $second"
send "second used last" 4-second-last
echo "--- first used last"; raise "$first"; windows "first raised"; send "first used last" 5-first-last
echo "--- both minimized, first used last"; for w in "$second" "$first"; do sys "set value of attribute \"AXMinimized\" of (first window whose name is \"$w\") to true"; sleep 2; done; windows "both minimized"; send "both were minimized" 6-minimized
echo "--- an ordinary window opens where it did"; raise "$home"; key 'keystroke "n" using command down'; sleep 5; windows "a new ordinary window"; screen 7-ordinary
echo "--- numbers"; kill $pid; sleep 4; pid=; launch numbers; private; windows "one private"
echo "Space commands:"; ./ax "$pid" menu | grep -i space | head; command_ "New Space" || true; sleep 4; screen 8-new-space; ./ax "$pid" dump | grep -iE "space|create|Private" | head -30
key 'key code 36'; sleep 4; screen 9-space-made; private; windows "after the first has a second Space"; screen 10-numbers; ./ax "$pid" dump | grep -oE "Private( [0-9]+)?(\||,|$)" | sort | uniq -c
cat web.log | tail -30; kill $pid; ls out; exit 0
