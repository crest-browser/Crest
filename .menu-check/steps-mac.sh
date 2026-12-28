
rclick() { at=$(./ax "$pid" find "$1" | sed -n "${2:-1}p"); [ -z "$at" ] && { echo "MISSING $1"; return; }; ./pointer right $at; sleep 2; }
lib() { rclick "library-button"; row "$1"; sleep 1; }
rowlike() { row "$(./ax "$pid" menu | sed -n 's/^  \[on \] \(.*\) | .*/\1/p' | grep "^$1" | head -1)"; }
walkpage() { key 'keystroke "example.com"'; key 'key code 36'; sleep 7; ./ax "$pid" state >/dev/null; sleep 2; click "Learn more"; sleep 6; }
page() { key 'keystroke "t" using command down'; sleep 2; key 'keystroke "example.com"'; key 'key code 36'; sleep 7; ./ax "$pid" state >/dev/null; sleep 2; }
controls() { page; click "Site Controls"; sleep 2; }
last() { row "$(./ax "$pid" menu | sed -n 's/^  \[on \] \(.*\) | .*/\1/p' | tail -1)"; }
settings() { key 'keystroke "," using command down'; sleep 4; }
launch page; settings; ./ax "$pid" dump | head -150; click "Personal"; sleep 2; state space; shot page; click "space-settings-menu"; menu a; shot page-menu; row "Rename"; sleep 1; state rename; click "space-settings-menu"; row "Edit Crest…"; sleep 1; state crest; click "space-settings-menu"; row "Move Up"; sleep 1; state up; click "space-settings-menu"; menu b; row "Artwork Credits"; sleep 1; state credits; shot credits
launch sub; settings; click "Personal"; sleep 2; click "space-settings-menu"; row "New Sub-Space"; sleep 3; state added; shot sub; ./ax "$pid" dump | grep space-group; click "space-settings-menu"; menu a; shot sub-menu; rowlike "Separate"; sleep 1; state separate; shot separate
launch delete; settings; click "Personal"; sleep 2; click "space-settings-menu"; rowlike "Delete"; sleep 1; state a; shot delete
launch join; settings; click "Personal"; sleep 2; click "space-settings-menu"; at=$(./ax "$pid" item "Make Sub-Space of" | head -1); ./pointer click $at; sleep 2; menu a; shot join; row "Work"; sleep 1; state a; shot join-ask
launch lock; settings; click "Personal"; sleep 2; click "space-settings-menu"; row "Lock Space"; sleep 2; click "space-settings-menu"; menu a; state a; shot lock
launch keys; settings; click "Shortcuts"; sleep 2; ./ax "$pid" dump | grep -i "actions for" | head -12; rclick "nothing"; click "Shortcut actions for New Tab"; menu a; shot keys; row "Clear Shortcut"; sleep 1; state cleared; click "Shortcut actions for New Tab"; menu b; row "Reset to Default"; sleep 1; state reset; click "Shortcut actions for New Tab"; row "Repeat While Held"; sleep 1; click "Shortcut actions for New Tab"; menu c
launch board; click "Spaces"; sleep 3; ./ax "$pid" dump | grep -i "board\|Move Space" | head; rclick "Move Space"; menu a; shot board; row "Rename"; sleep 2; state rename; shot board-rename
