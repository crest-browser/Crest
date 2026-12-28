
rclick() { at=$(./ax "$pid" find "$1" | sed -n "${2:-1}p"); [ -z "$at" ] && { echo "MISSING $1"; return; }; ./pointer right $at; sleep 2; }
lib() { rclick "library-button"; row "$1"; sleep 1; }
rowlike() { row "$(./ax "$pid" menu | sed -n 's/^  \[on \] \(.*\) | .*/\1/p' | grep "^$1" | head -1)"; }
walkpage() { key 'keystroke "example.com"'; key 'key code 36'; sleep 7; ./ax "$pid" state >/dev/null; sleep 2; click "Learn more"; sleep 6; }
page() { key 'keystroke "t" using command down'; sleep 2; key 'keystroke "example.com"'; key 'key code 36'; sleep 7; ./ax "$pid" state >/dev/null; sleep 2; }
controls() { page; click "Site Controls"; sleep 2; }
last() { row "$(./ax "$pid" menu | sed -n 's/^  \[on \] \(.*\) | .*/\1/p' | tail -1)"; }
launch tile; controls; state open; shot tile-open; ./ax "$pid" dump | grep -iE "site-control|Copy Link|slot"; rclick "Copy Link"; menu a; shot tile; row "Move Right"; state right; rclick "Copy Link"; menu b; row "Move Left"; state left
launch tile-remove; controls; rclick "Copy Link"; row "Remove from Actions"; state a; rclick "Share…"; rclick "Share"; menu a; row "Reset to Default"; state reset
launch tile-edit; controls; rclick "Copy Link"; row "Edit Actions…"; state a; shot tile-edit; rclick "site-controls-slot-2"; menu slot
launch tile-replace; controls; rclick "Copy Link"; at=$(./ax "$pid" item "Replace With" | head -1); ./pointer click $at; sleep 2; menu a; shot tile-replace; row "Print…"; state a
launch chip; controls; click "site-control-open-in-space"; menu a; shot chip; last; sleep 3; state a; shot chip-moved
launch perm; controls; click "site-control-permissions"; sleep 1; state page; click "site-permission-camera"; menu camera; shot perm; row "Block"; state blocked; shot perm-blocked; click "site-permission-popups"; menu popups; row "Allow"; state allowed; click "site-permission-camera"; row "Ask"; state asked
launch pip; controls; click "site-control-site-settings"; sleep 1; click "site-automatic-picture-in-picture"; menu a; shot pip; row "Block"; state a
launch quick; key 'keystroke "n" using {command down, option down, shift down}'; sleep 4; key 'key code 53'; sleep 1; key 'keystroke "example.com"'; key 'key code 36'; sleep 8; ./ax "$pid" find Back; shot quick; click "Learn more"; sleep 6; at=$(./ax "$pid" find "Back" | tail -1); ./pointer right $at; sleep 2; menu a; shot quick-back; rowlike "Example"; sleep 4; state back; click "Site Controls"; sleep 2; state controls; shot quick-controls
