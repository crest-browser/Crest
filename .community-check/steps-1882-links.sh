windows() { echo "WINDOWS $VERSION $1"; osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get name of every window" 2>&1; }
visit() { key 'keystroke "l" using command down'; sleep 1; key "keystroke \"127.0.0.1:8810/$1\""; sleep 0.5; key 'key code 36'; sleep 6; ./ax "$pid" state > /dev/null; }
command_() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid)" -e 'repeat with m in menu bar items of menu bar 1' -e "if exists menu item \"$1\" of menu 1 of m then" -e "click menu item \"$1\" of menu 1 of m" -e 'return "chose it in " & name of m' -e 'end if' -e 'end repeat' -e 'return "NOT IN A MENU"' -e 'end tell' 2>&1; }
launch private; visit green; windows start; se "set position of window 1 to {60, 60}"; sleep 1
p=$(./ax "$pid" find "peek link" | head -1); ./pointer right $p; sleep 1.5; echo "LINK MENU"; ./ax "$pid" menu | head -30; key 'key code 53'; sleep 1
for i in 1 2 3; do
  osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to perform action \"AXRaise\" of (last window whose name is \"green\")" 2>&1; sleep 1.5
  command_ "Open Page in Private Window"; sleep 7; windows "after page $i"
done
screencapture -x out/8-three-pages.png; kill $pid; exit 0
