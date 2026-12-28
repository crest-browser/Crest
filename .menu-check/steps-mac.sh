
rclick() { at=$(./ax "$pid" find "$1" | sed -n "${2:-1}p"); [ -z "$at" ] && { echo "MISSING $1"; return; }; ./pointer right $at; sleep 2; }
lib() { rclick "library-button"; row "$1"; sleep 1; }
rowlike() { row "$(./ax "$pid" menu | sed -n 's/^  \[on \] \(.*\) | .*/\1/p' | grep "^$1" | head -1)"; }
walkpage() { key 'keystroke "example.com"'; key 'key code 36'; sleep 7; ./ax "$pid" state >/dev/null; sleep 2; click "Learn more"; sleep 6; }
page() { key 'keystroke "t" using command down'; sleep 2; key 'keystroke "example.com"'; key 'key code 36'; sleep 7; ./ax "$pid" state >/dev/null; sleep 2; }
controls() { page; click "Site Controls"; sleep 2; }
last() { row "$(./ax "$pid" menu | sed -n 's/^  \[on \] \(.*\) | .*/\1/p' | tail -1)"; }
settings() { key 'keystroke "," using command down'; sleep 4; }
proc() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to $1"; }
dev() { page; proc 'click (first menu item of menu 1 of menu bar item "Develop" of menu bar 1 whose name contains "Developer Toolbar")'; sleep 2; }
splitdev() { key 'keystroke "l" using command down'; sleep 2; key 'keystroke "example.com"'; key 'key code 36'; sleep 7; ./ax "$pid" state >/dev/null; proc 'click (first menu item of menu 1 of menu bar item "Develop" of menu bar 1 whose name contains "Developer Toolbar")'; sleep 2; narrow 900; ./ax "$pid" dump | grep -iE "develop" | head; }
narrow() { proc "set size of window 1 to {${1:-820}, 760}"; sleep 2; }
view() { click "Viewport Preview"; }
launch view; dev; ./ax "$pid" dump | grep -iE "develop|viewport|capture" | head -20; view; menu a; shot view; row "Phone — 390 × 844"; sleep 2; state phone; shot phone; view; menu b; row "Custom"; sleep 2; state custom; shot custom; key 'key code 53'; sleep 1; view; menu c; row "Normal — Preview Off"; sleep 2; view; menu d; shot normal
launch tools; splitdev; shot narrow; click "Developer Tools"; menu a; shot tools; row "Copy Page Link"; sleep 1; state copied; echo "PASTE $(pbpaste)"; click "Developer Tools"; row "Capture"; sleep 2; state capture; shot capture; key 'key code 53'; sleep 1; click "Developer Tools"; at=$(./ax "$pid" item "Capture Window" | head -1); ./pointer click $at; sleep 2; menu sub; shot sub; row "Copy Full Page Capture"; sleep 3; state full; echo "CLIP $(osascript -e 'clipboard info')"; click "Developer Tools"; at=$(./ax "$pid" item "Capture Window" | head -1); ./pointer click $at; sleep 2; row "Capture in Portrait Mode"; sleep 4; state portrait; shot portrait
launch inspect; splitdev; click "Developer Tools"; row "Toggle Console"; sleep 4; state console; shot console; click "Developer Tools"; row "Inspect Element"; sleep 3; shot elements
launch quick; key 'keystroke "n" using {command down, option down, shift down}'; sleep 4; key 'keystroke "example.com"'; key 'key code 36'; sleep 8; proc 'click (first menu item of menu 1 of menu bar item "Develop" of menu bar 1 whose name contains "Developer Toolbar")'; sleep 2; shot quick; view; menu a; row "Phone — 390 × 844"; sleep 2; state phone; shot quick-phone; click "Developer Tools"; menu b; row "Copy Page Link"; sleep 1; state copied
