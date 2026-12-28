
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
launch numbers; settings; click "Shortcuts"; sleep 2; ./pointer click 1100 173; sleep 1; key 'keystroke "Select Tab"'; sleep 2; click "Actions for Select Tab 1–9"; rowlike "Select Tab 3"; sleep 2; state picked; shot numbers-picked; key 'keystroke "8" using {command down, option down}'; sleep 2; state recorded; shot numbers-recorded; click "Actions for Select Tab 1–9"; menu after; shot numbers-after
