menubar() { osascript -e 'tell application "System Events" to tell (first process whose unix id is '"$pid"') to set frontmost to true' -e 'tell application "System Events" to tell (first process whose unix id is '"$pid"') to click menu item "Customize Layout…" of menu 1 of menu item "Layout" of menu "View" of menu bar 1'; sleep 3; }
launch hidden; menubar; ./pointer click 384 560; sleep 2; shot editor; state editor
./pointer click 1607 579; sleep 2; shot toggled;
click "Done"; sleep 2; state hidden; ./pointer move 384 560; sleep 1; shot hidden; ./pointer move 384 556; sleep 1; ./ax "$pid" dump | grep -A1 -B1 "Space actions"; click "Space actions"; menu hidden; shot hidden-menu; row "New Folder"; state folder; shot hidden-folder
