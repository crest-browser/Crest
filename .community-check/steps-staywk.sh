# What the address names when a page asks before it goes and the person stays, in Chromium and in WebKit.
A=127.0.0.1:8810/leave; B=localhost:8811/green
menu_() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid)" -e "click menu bar item \"Page\" of menu bar 1" -e "delay 1.5" -e "click menu item \"$1\" of menu 1 of menu bar item \"Page\" of menu bar 1" -e 'end tell' 2>&1 | tail -1 | cut -c1-120; sleep 8; }
engine() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get name of every menu item of menu 1 of menu bar item \"Page\" of menu bar 1" 2>&1 | tr ',' '\n' | grep -iE "webkit|chromium" | tr '\n' ';'; }
names() { ./ax "$pid" state > /dev/null; ./ax "$pid" dump | grep -oE "(127\.0\.0\.1:8810|localhost:8811)[^|(]*" | sort | uniq -c | tr -s ' \n' ' '; ./ax "$pid" state | grep -oE "(127\.0\.0\.1:8810|localhost:8811)[^|]*" | sort | uniq -c | tr -s ' \n' ' '; }
say() { echo "SAY $VERSION $E $1 | names: $(names) | text: $(./ax "$pid" state | grep -oE "page A asks first|green page|TextField.*text:[a-z]{1,6} " | sort -u | tr -s ' \n' ' ') | buttons: $(./ax "$pid" state | grep -oE "Button (Stay|Leave|Cancel)[^|]*" | tr '\n' ' ')"; shot "$E-$2"; }
to() { key 'keystroke "l" using command down'; sleep 1; key "keystroke \"$1\""; sleep 0.6; key 'key code 117'; sleep 0.3; key 'key code 36'; sleep ${2:-4}; }
letter() { at=$(./ax "$pid" find box | head -1); [ -z "$at" ] && at="420 300"; ./pointer click $at; sleep 1; key 'keystroke "x"'; sleep 1; }
answer() { ./ax "$pid" press "$1"; sleep 3; }
fresh() { key 'keystroke "t" using command down'; sleep 2; key "keystroke \"$A\""; sleep 0.6; key 'key code 117'; sleep 0.3; key 'key code 36'; sleep 5; menu_ "Open Page in WebKit"; sleep 6; echo "ENGINE now, the menu offers: $(engine)"; letter; letter; }
launch stay
E=webkit
fresh; say "1 before" 1a-before; to "$B" 6; say "1 asked" 1b-asked; answer "Stay on Page"; say "1 after Stay on Page" 1c-stayed
fresh; at=$(./ax "$pid" find "to page B" | head -1); echo "link at $at"; ./pointer click ${at:-420 400}; sleep 6; say "2 link asked" 2a; answer "Stay on Page"; say "2 after stay" 2b
letter; key 'keystroke "w" using command down'; sleep 4; say "3 close asked" 3a; answer "Stay on Page"; say "3 after stay" 3b
kill $pid; ls out; exit 0
