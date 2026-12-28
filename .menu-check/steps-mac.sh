menubar() { osascript -e 'tell application "System Events" to tell (first process whose unix id is '"$pid"') to set frontmost to true' -e 'tell application "System Events" to tell (first process whose unix id is '"$pid"') to click menu item "Customize Layout…" of menu 1 of menu item "Layout" of menu "View" of menu bar 1'; sleep 3; }
launch hidden; menubar; ./pointer click 384 560; sleep 2; shot editor; state editor
for i in 1 2 3; do ./ax "$pid" find "Hide Space Title" | grep -q . && break; ./pointer wheel 900 650 -400; sleep 1; done
click "Hide Space Title"; shot toggled; ./ax "$pid" dump | grep -i -A2 -B2 "title" | cut -c1-160
click "Done"; sleep 2; state hidden; ./pointer move 384 560; sleep 1; shot hidden; click "Space actions"; menu hidden; shot hidden-menu; row "New Folder"; state folder; shot hidden-folder
