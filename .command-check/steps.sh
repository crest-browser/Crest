one() { front; for t in "$2" "$3"; do if osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to click menu item \"$t\" of menu 1 of menu bar item \"$1\" of menu bar 1" >/dev/null 2>&1; then sleep "${4:-2}"; seen "MENU $1 > $t"; return; fi; done; echo "NO MENU ITEM $2 / $3"; }
run() { front; se 'keystroke "t" using command down' >/dev/null; sleep 1; se "keystroke \"$1\""; sleep 2; se 'key code 125'; sleep 1; [ -z "${3:-}" ] || shot "$3"; se 'key code 36'; sleep "${2:-3}"; seen "PALETTE $1"; }
sleep 3; osascript -e 'tell application "System Events" to click button "Don’t Allow" of window 1 of process "UserNotificationCenter"' >/dev/null 2>&1
seen start
go t example.com "new tab example.com"
go t example.net "new tab example.net"
pick Page "Clear Cache for This Site" 0.6
shot cache
sleep 4
pick Page "Clear Cookies for This Site" 0.6
shot cookies
sleep 4
one Tabs "Save Tab" "Save or Unsave Tab"
one Tabs "Unsave Tab" "Save or Unsave Tab"
one Tabs "Pin Tab" "Pin or Unpin Tab"
menus saved
one Tabs "Unpin Tab" "Pin or Unpin Tab"
run "duplicate tab" 4 palette
run "copy page title" 1; clip
run "zoom in" 1
run "actual size" 1
run "hide sidebar" 2
key "sidebar back" 'keystroke "s" using command down'
run "clear cookies" 1
run "show history" 2
key "history away" 'keystroke "y" using command down'
pick Tabs "Split With Next Tab" 3
key "separate" 'keystroke "u" using {command down, option down}' 3
key "clear other tabs" 'keystroke "k" using {command down, shift down}' 3
shot cleared
key "reopen after clearing" 'keystroke "t" using {command down, shift down}' 4
pick File "New Quick Window" 4
key "escape palette in quick" 'key code 53'
key "close quick" 'keystroke "w" using command down' 3
key "close quick again" 'keystroke "w" using command down' 3
key "close last window" 'keystroke "w" using {command down, shift down}' 3
menus none
shot none
key "new tab with no window" 'keystroke "t" using command down' 4
key escape 'key code 53'
key "close window" 'keystroke "w" using {command down, shift down}' 3
pick File "New Quick Window" 4
shot quickalone
