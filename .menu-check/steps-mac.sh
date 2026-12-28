
rclick() { at=$(./ax "$pid" find "$1" | sed -n "${2:-1}p"); [ -z "$at" ] && { echo "MISSING $1"; return; }; ./pointer right $at; sleep 2; }
lib() { rclick "library-button"; row "$1"; sleep 1; }
rowlike() { row "$(./ax "$pid" menu | sed -n 's/^  \[on \] \(.*\) | .*/\1/p' | grep "^$1" | head -1)"; }
walkpage() { key 'keystroke "example.com"'; key 'key code 36'; sleep 7; ./ax "$pid" state >/dev/null; sleep 2; click "Learn more"; sleep 6; }
page() { key 'keystroke "t" using command down'; sleep 2; key 'keystroke "example.com"'; key 'key code 36'; sleep 7; ./ax "$pid" state >/dev/null; sleep 2; }
controls() { page; click "Site Controls"; sleep 2; }
last() { row "$(./ax "$pid" menu | sed -n 's/^  \[on \] \(.*\) | .*/\1/p' | tail -1)"; }
settings() { key 'keystroke "," using command down'; sleep 4; }
spacepage() { click "Show Spaces"; sleep 3; click "space-board-settings" 2; sleep 3; }
work() { click "Show Spaces"; sleep 3; click "space-board-settings" 1; sleep 3; }
launch numbers; settings; click "Shortcuts"; sleep 2; ./pointer click 1100 173; sleep 1; key 'keystroke "tab"'; sleep 2; ./ax "$pid" dump | grep "Actions for"; shot numbers-list; at=$(./ax "$pid" dump | grep "Actions for" | grep -E "[0-9]\|" | head -1 | sed 's/.*Actions for \([^|]*\)|.*/\1/'); echo "ROW $at"; click "Actions for $at"; menu a; at=$(./ax "$pid" item "Change One Number" | head -1); [ -n "$at" ] && ./pointer click $at; sleep 2; menu sub; shot numbers
launch site; controls; click "site-control-permissions"; sleep 1; click "site-permission-camera"; row "Block"; sleep 1; key 'key code 53'; key 'key code 53'; work; click "Privacy"; sleep 3; ./ax "$pid" dump | grep -iE "example|menubutton|heading|remove" | head -40; shot site-page; at=$(./ax "$pid" find "Remove data for example.com" | head -1); echo "DATA $at"; click "Remove data for example.com"; state data; at=$(./ax "$pid" find "Block" | head -1); echo "AT $at"; click "Block"; menu a; shot site; row "Allow"; sleep 1; state allowed; click "Allow"; menu b; row "Ask Again"; sleep 1; state asked; shot site-asked
