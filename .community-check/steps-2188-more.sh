# Which engine JioHotstar's addresses open in, by what the Page menu offers.
launch hotstar
other() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid)" -e 'get name of every menu item of menu 1 of menu bar item "Page" of menu bar 1' -e 'end tell' 2>&1 | tr ',' '\n' | grep -iE "webkit|chromium" | tr '\n' ';'; }
go() { key 'keystroke "t" using command down'; sleep 2; key "keystroke \"$1\""; sleep 0.8; key 'key code 117'; sleep 0.3; key 'key code 36'; sleep ${3:-14}; echo "SAY $1 | menu offers: $(other)"; shot "$2"; }
go "127.0.0.1:8810/hot" 7-link 5; ./pointer click 800 450; sleep 14; echo "SAY clicked link | menu offers: $(other)"; shot 8-clicked
menu_() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid)" -e "click menu bar item \"Page\" of menu bar 1" -e "delay 1.5" -e "click menu item \"$1\" of menu 1 of menu bar item \"Page\" of menu bar 1" -e 'end tell' 2>&1 | tail -1 | cut -c1-120; sleep 12; }
echo "--- the person chooses Chromium"; menu_ "Open Page in Chromium"; echo "SAY after choosing | menu offers: $(other)"; shot 10-chosen
go "https://www.hotstar.com/us" 11-again; echo "--- and back"; menu_ "Open Page in WebKit"; echo "SAY after choosing back | menu offers: $(other)"; go "https://www.hotstar.com/us" 12-back
ps -p $pid | tail -1; kill $pid; ls out
