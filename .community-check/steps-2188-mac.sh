# Which engine JioHotstar's addresses open in, by what the Page menu offers.
launch hotstar
other() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid)" -e 'get name of every menu item of menu 1 of menu bar item "Page" of menu bar 1' -e 'end tell' 2>&1 | tr ',' '\n' | grep -iE "webkit|chromium" | tr '\n' ';'; }
go() { key 'keystroke "t" using command down'; sleep 2; key "keystroke \"$1\""; sleep 0.8; key 'key code 117'; sleep 0.3; key 'key code 36'; sleep ${3:-14}; echo "SAY $1 | menu offers: $(other)"; shot "$2"; }
go "https://www.hotstar.com/us" 1-www; go "hotstar.com/" 2-bare; go "https://jiohotstar.com/" 3-jio; go "https://www.jiohotstar.com/" 4-wwwjio; go "https://www.netflix.com/" 5-netflix; go "https://example.com/" 6-example 6
echo "--- a Hotstar page from a link on another page"; python3 - <<'P'
open("link.html","w").write('<body style="margin:0"><a href="https://www.hotstar.com/us" style="display:block;height:700px;font-size:60px">Hotstar</a>')
P
python3 -m http.server 8822 >/dev/null 2>&1 & sleep 1
go "127.0.0.1:8822/link.html" 7-link 5; ./pointer click 800 450; sleep 14; echo "SAY clicked link | menu offers: $(other)"; shot 8-clicked
echo "--- the player"; go "https://www.hotstar.com/us/sports/cricket" 9-sports; ps -p $pid | tail -1; kill $pid; ls out
