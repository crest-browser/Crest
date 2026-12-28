
rclick() { at=$(./ax "$pid" find "$1" | sed -n "${2:-1}p"); [ -z "$at" ] && { echo "MISSING $1"; return; }; ./pointer right $at; sleep 2; }
lib() { rclick "library-button"; row "$1"; sleep 1; }
rowlike() { row "$(./ax "$pid" menu | sed -n 's/^  \[on \] \(.*\) | .*/\1/p' | grep "^$1" | head -1)"; }
walkpage() { key 'keystroke "example.com"'; key 'key code 36'; sleep 7; ./ax "$pid" state >/dev/null; sleep 2; click "Learn more"; sleep 6; }
launch arch; lib Archive; rclick "Restore Remote launch brief"; menu a; shot arch; rowlike "Only "; state only; shot arch-only
launch arch-x; lib Archive; rclick "Restore Completed design review"; rowlike "Exclude "; state x
launch arch-remove; lib Archive; rclick "Restore Completed design review"; row "Remove from Archive"; state a
launch hist; lib History; rclick "Open Atlas research summary"; menu a; shot hist; rowlike "Only "; state only
launch hist-remove; lib History; rclick "Open Atlas research summary"; row "Remove from History"; state a
launch all; rclick "library-button"; row Archive; click "All"; rclick "Restore Completed design review"; menu a; shot all; rowlike "Only "; state only
launch grid; lib Archive; click "Show as Grid"; rclick "Restore Completed design review"; menu a; shot grid
launch down; lib Downloads; rclick "Show in Finder" 1; menu row; shot down; rowlike "Only "; state only
launch down-remove; lib Downloads; rclick "Show in Finder" 2; menu row; rowlike "Remove"; state a
launch down-live; lib Downloads; at=$(./ax "$pid" find "Cancel Download" | head -1); set -- $at; ./pointer right $(echo "$1 - 90" | bc) $2; sleep 2; menu live; shot down-live
launch down-file; lib Downloads; click "Download Actions"; menu a; shot down-file; row "Open"; state open
launch down-finder; lib Downloads; click "Download Actions"; row "Show in Finder"; sleep 3; shot down-finder
launch back; key 'keystroke "t" using command down'; sleep 2; walkpage; rclick "Back"; menu back; shot back; rowlike "Example"; sleep 4; state back; rclick "Forward"; menu forward; shot forward; row "Show Full History"; state history; rclick "Forward"; menu shown
launch back-none; rclick "Back"; menu a; shot back-none
launch quick; key 'keystroke "n" using {command down, option down, shift down}'; sleep 4; walkpage; shot quick; ./ax "$pid" find Back; rclick "Back"; menu a; shot quick-back; rowlike "Example"; sleep 4; state back; rclick "Forward"; row "Show Full History"; sleep 2; state history; shot quick-history
