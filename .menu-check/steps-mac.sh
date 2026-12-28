
bg() { at=$(./ax "$pid" find "Sidebar background" | sed -n "${1:-1}p"); [ -z "$at" ] && { echo "MISSING background"; return; }; ./pointer right $at; sleep 2; }
rclick() { at=$(./ax "$pid" find "$1" | sed -n "1p"); [ -z "$at" ] && { echo "MISSING $1"; return; }; ./pointer right $at; sleep 2; }
launch bg; ./ax "$pid" dump | grep "Sidebar background"; bg; menu plain; shot bg; row "Edit Space…"; state edit; shot bg-edit
launch bg-collapse; bg; row "Collapse All Folders"; state a; bg; menu again
launch bg-new; bg; row "New Space…"; state a; shot bg-new
launch bg-sub; bg; row "New Sub-Space"; state a; shot bg-sub
launch bg-layout; bg; row "Customize Layout…"; state a; shot bg-layout
launch bg-private; key 'keystroke "n" using {command down, shift down}'; sleep 4; bg; menu private; shot bg-private
launch bg-blank; key 'keystroke "n" using {command down, option down}'; sleep 4; bg; menu blank; shot bg-blank
launch bg-manager; click "Show Spaces"; sleep 2; bg 1; menu card; shot bg-card; row "Edit Space…"; state a; shot bg-card-edit
launch bg-manager-new; click "Show Spaces"; sleep 2; bg 2; row "New Space…"; state a; shot bg-card-new
launch lib; rclick "library-button"; menu a; shot lib; row "Archive"; state archive; shot lib-archive; rclick "library-button"; row "History"; state history; rclick "library-button"; row "Downloads"; state downloads
launch quick; key 'keystroke "n" using {command down, option down, shift down}'; sleep 4; state open; click "Choose Destination Space"; menu a; shot quick
key 'key code 53'; sleep 1; key 'keystroke "example.com"'; key 'key code 36'; sleep 6; state page; click "Choose Destination Space"; row "$(./ax "$pid" menu | sed -n 's/^  \[on \] \(.*\) | .*/\1/p' | tail -1)"; sleep 2; state moved; shot quick-moved
launch peek; key 'keystroke "t" using command down'; sleep 2; key 'keystroke "example.com"'; key 'key code 36'; sleep 7; at=$(./ax "$pid" find "Learn more" | head -1); [ -z "$at" ] && at=$(./ax "$pid" find "More information..." | head -1); echo "link $at"; ./pointer shift $at; sleep 6; shot peek; state peek; click "Choose Destination Space"; menu a; shot peek-menu; row "$(./ax "$pid" menu | sed -n 's/^  \[on \] \(.*\) | .*/\1/p' | tail -1)"; sleep 3; state moved; shot peek-moved
