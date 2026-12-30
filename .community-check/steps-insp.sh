# An inspector in a window of its own: Option-Command-I and Command-W, there and in the browser window. Works for both engines.
swiftc -O -o hold "$here/hold.swift"
insp() { key 'keystroke "i" using {command down, option down}'; sleep ${1:-3}; }
w() { key 'keystroke "w" using command down'; sleep 2.5; }
front() { se 'get name of value of attribute "AXFocusedWindow"'; }
say() { echo "SAY $VERSION $1 | key window: $(front) | windows: $(se 'get name of every window') | tabs: $(./ax "$pid" dump | grep -cE "sidebar-tab|tab-row")"; screencapture -x "out/$2.png"; }
back() { for i in 1 2; do se 'perform action "AXRaise" of (first window whose name is "'"$1"'")' > /dev/null; se 'set value of attribute "AXMain" of (first window whose name is "'"$1"'") to true' > /dev/null; sleep 1; done; }
isapart() { se 'get name of value of attribute "AXFocusedWindow"' | grep -qE "DevTools|Web Inspector"; }
apart() { isapart && { echo "APART already"; return; }
  for try in 1 2; do
    at=$(./ax "$pid" find "Customize and control DevTools" | tail -1)
    if [ -n "$at" ]; then ./pointer click $at; sleep 2; ./ax "$pid" dump | grep -iE "dock" | head -6; at=$(./ax "$pid" find "Undock into separate window" | head -1); [ -n "$at" ] && ./pointer click $at
    else ./ax "$pid" press "Detach into separate window"; ./ax "$pid" dump | grep -iE "detach" | head -2; fi
    sleep 4; isapart && { echo "APART yes"; return; }; key 'key code 53'; sleep 1
  done; echo "WRONG could not undock"; }
launch insp
page red; say "1 a page" 01-page
insp 5; say "1 docked inspector opened" 01-docked; insp; say "1 docked, pressed again" 01-docked-again; insp 5
./ax "$pid" dump | grep -iE "dock|detach|separate|inspector|devtools" | head -12
apart; say "2 in a window of its own" 02-apart
back red; say "2 the page in front again" 02-page-front; insp; say "2 pressed over the page" 02-brought-forward
insp; say "3 pressed in the inspector" 03-closed
insp 5; say "4 opened again" 04-again; back red; ./hold 34 12 cmd opt; sleep 3; say "4 held over the page" 04-held
w; say "5 Command-W in the inspector" 05-w
insp 5; key 'keystroke "1+41"'; sleep 1; key 'keystroke "a" using command down'; key 'keystroke "c" using command down'; sleep 1; key 'keystroke "z" using command down'; sleep 1; say "6 typed and edited in the inspector" 06-typed
key 'keystroke "," using command down'; sleep 4; say "7 Settings over it" 07-settings; insp; say "7 pressed in Settings" 07-settings-i; w; say "7 Command-W in Settings" 07-settings-w
se 'click (first menu item of menu 1 of menu bar item 2 of menu bar 1 whose name contains "About")'; sleep 2; say "7 About over it" 07-about; w; say "7 Command-W in About" 07-about-w
back red; page green; insp 5; apart; say "8 a second page with its own inspector" 08-two; w; say "8 Command-W in the second" 08-two-w; w; say "8 Command-W once more" 08-two-ww
back green; say "9 back at the page" 09-page; w; say "9 Command-W in the browser window closes a tab" 09-tab
key 'keystroke "n" using {command down, shift down}'; sleep 5; page blue; insp 5; say "10 private, inspector open" 10-private; apart; say "10 private, apart" 10-private-apart; w; say "10 private, Command-W" 10-private-w; insp 5; back blue; insp; say "10 private, brought forward" 10-private-front; insp; say "10 private, pressed in it" 10-private-i
echo "still running: $(ps -o pid= -p "$pid")"; ls ~/Library/Logs/DiagnosticReports 2>/dev/null | head; kill $pid; ls out; exit 0
