# What the address names when a page asks before it goes and the person stays, in Chromium and in WebKit.
A=127.0.0.1:8810/leave; B=localhost:8811/green
menu_() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid)" -e "click menu bar item \"Page\" of menu bar 1" -e "delay 1.5" -e "click menu item \"$1\" of menu 1 of menu bar item \"Page\" of menu bar 1" -e 'end tell' 2>&1 | tail -1 | cut -c1-120; sleep 8; }
engine() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get name of every menu item of menu 1 of menu bar item \"Page\" of menu bar 1" 2>&1 | tr ',' '\n' | grep -iE "webkit|chromium" | tr '\n' ';'; }
names() { ./ax "$pid" state > /dev/null; ./ax "$pid" dump | grep -oE "(127\.0\.0\.1:8810|localhost:8811)[^|(]*" | sort | uniq -c | tr -s ' \n' ' '; ./ax "$pid" state | grep -oE "(127\.0\.0\.1:8810|localhost:8811)[^|]*" | sort | uniq -c | tr -s ' \n' ' '; }
say() { echo "SAY $VERSION $E $1 | names: $(names) | text: $(./ax "$pid" state | grep -oE "page A asks first|green page|TextField.*text:[a-z]{1,6} " | sort -u | tr -s ' \n' ' ') | buttons: $(./ax "$pid" state | grep -oE "Button (Stay|Leave|Cancel)[^|]*" | tr '\n' ' ')"; shot "$E-$2"; }
to() { key 'keystroke "l" using command down'; sleep 1; key "keystroke \"$1\""; sleep 0.6; key 'key code 117'; sleep 0.3; key 'key code 36'; sleep ${2:-4}; }
letter() { at=$(./ax "$pid" find box | head -1); [ -z "$at" ] && at="420 300"; ./pointer click $at; sleep 1; key 'keystroke "x"'; sleep 1; }
answer() { ./ax "$pid" press "$1"; sleep 3; }
fresh() { key 'keystroke "t" using command down'; sleep 2; key "keystroke \"$A\""; sleep 0.6; key 'key code 117'; sleep 0.3; key 'key code 36'; sleep 5; [ $E = webkit ] && menu_ "Open Page in WebKit"; letter; echo "ENGINE $E, the menu offers: $(engine)"; }
launch stay
for E in chromium webkit; do
  fresh; say "1a before" 1a-before; to "$B"; say "1a asked" 1b-asked; answer "Stay on Page"; say "1a after Stay on Page" 1c-stayed
  fresh; to "$B"; se 'set frontmost to true' > /dev/null; key 'key code 53'; sleep 3; say "1b after Escape" 1d-escape; ./ax "$pid" press "Stay on Page"; sleep 2
  fresh; to "$B"; answer "Leave Page"; say "2 after Leave Page" 2-left
  key 'keystroke "t" using command down'; sleep 2; to "$B"; to "$A"; [ $E = webkit ] && menu_ "Open Page in WebKit"; letter; say "3 B then A" 3a; key 'keystroke "[" using command down'; sleep 4; say "3 asked on Back" 3b; answer "Stay on Page"; say "3 after stay" 3c-back-stayed
  fresh; at=$(./ax "$pid" find "to page B" | head -1); ./pointer click ${at:-420 400}; sleep 4; say "4 link asked" 4a; answer "Stay on Page"; say "4 after stay" 4b-link-stayed
  letter; key 'keystroke "w" using command down'; sleep 3; say "5 close asked" 5a; answer "Stay on Page"; say "5 after stay" 5b-close-stayed
done
kill $pid; ls out; exit 0
