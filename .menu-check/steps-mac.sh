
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
launch numbers; settings; click "Shortcuts"; sleep 2; ./pointer click 1100 173; sleep 1; key 'keystroke "Select Tab"'; sleep 2; click "Actions for Select Tab 1–9"; menu a; shot numbers; at=$(./ax "$pid" item "Change One Number" | head -1); echo "AT $at"; [ -n "$at" ] && ./pointer click $at; sleep 2; menu sub; shot numbers-sub; row "3"; sleep 2; state picked; shot numbers-picked
launch site; controls; click "site-control-permissions"; sleep 1; click "site-permission-camera"; row "Block"; sleep 1; key 'key code 53'; key 'key code 53'; work; click "Privacy"; sleep 3; click "Camera for https://example.com"; menu a; shot site; row "Allow"; sleep 1; click "Camera for https://example.com"; menu b; shot site-allowed; row "Ask Again"; sleep 1; state asked; shot site-asked
