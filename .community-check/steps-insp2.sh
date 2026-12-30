# A docked inspector whose page is then shown by a second window: do its keys still close it? And a minimized inspector window.
insp() { key 'keystroke "i" using {command down, option down}'; sleep ${1:-3}; }
say() { echo "SAY $VERSION $1 | key window: $(se 'get name of value of attribute "AXFocusedWindow"') | windows: $(se 'get name of every window')"; screencapture -x "out/$2.png"; }
isapart() { se 'get name of value of attribute "AXFocusedWindow"' | grep -qE "DevTools|Web Inspector"; }
apart() { isapart && { echo "APART already"; return; }
  for try in 1 2; do
    at=$(./ax "$pid" find "Customize and control DevTools" | tail -1)
    if [ -n "$at" ]; then ./pointer click $at; sleep 2; ./ax "$pid" dump | grep -iE "dock" | head -6; at=$(./ax "$pid" find "Undock into separate window" | head -1); [ -n "$at" ] && ./pointer click $at
    else ./ax "$pid" press "Detach into separate window"; ./ax "$pid" dump | grep -iE "detach" | head -2; fi
    sleep 4; isapart && { echo "APART yes"; return; }; key 'key code 53'; sleep 1
  done; echo "WRONG could not undock"; }
launch insp2
page red; insp 5; say "1 docked" 21-docked
key 'keystroke "n" using command down'; sleep 5; se "set position of window 1 to {300, 200}"; sleep 1; say "2 a second window" 22-second
for n in "Show Here" "Show in This Window" "Use Here"; do ./ax "$pid" press "$n"; done; at=$(./ax "$pid" find red | sed -n 1p); echo "red at $(./ax "$pid" find red | tr '\n' ';')"; ./pointer click $at; sleep 3; say "3 the page chosen there" 23-moved
insp; say "4 the keys once" 24-once; insp; say "4 the keys again" 25-again
launch insp3
page green; insp 5; apart; say "5 apart" 26-apart
se 'set value of attribute "AXMinimized" of value of attribute "AXFocusedWindow" to true'; sleep 3; say "6 minimized" 27-min; insp; say "6 the keys over the page" 28-min-back
kill $pid; ls out; exit 0
