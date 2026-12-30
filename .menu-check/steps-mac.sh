at() { read -r x y w h <<< "$(osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get {position, size} of window 1" | tr -d ',')"; ./pointer click $((x + w * 65 / 100)) $((y + h * $1 / 100)); sleep 1; }
site() { echo "$*" > /tmp/menu/site; sleep 1; }
enter() { key 'keystroke "l" using command down'; sleep 1; key "keystroke \"http://$1\""; sleep 1; key 'key code 36'; sleep 5; }
open_page() { site "mark $VERSION $1"; key 'keystroke "t" using command down'; sleep 3; key "keystroke \"http://${2:-127.0.0.1:8810/leave}\""; sleep 1; key 'key code 36'; sleep 5; }
typed() { at 30; key 'keystroke "ab"'; sleep 1; site "typed $VERSION $1"; }
asked() { shot "$1"; ./ax "$pid" find "Leave Page" | grep -q . && site "ASKED $1" || site "NOT ASKED $1"; }
stay() { click "Stay on Page"; shot "$1-stay"; site "stayed $1"; }
leave() { asked "$1-again"; click "Leave Page"; sleep 3; asked "$1-left"; }
both() { asked "$1"; stay "$1"; eval "$2"; leave "$1"; }
launch u
open_page busy "127.0.0.1:8810/leave?busy"; typed busy; enter localhost:8811/green; both busy "enter localhost:8811/green"
open_page busy-close "127.0.0.1:8810/leave?busy"; typed busy-close; key 'keystroke "w" using command down'; sleep 4; both busy-close "key 'keystroke \"w\" using command down'; sleep 4"
open_page other-link; typed other-link; at 72; sleep 3; both other-link "at 72; sleep 3"
open_page first-click; typed first-click; key 'keystroke "l" using command down'; sleep 2; shot first-click-open; at 72; sleep 3; both first-click "key 'keystroke \"l\" using command down'; sleep 2; at 72; sleep 3"
open_page hop; typed hop; at 82; sleep 3; both hop "at 82; sleep 3"
open_page close-tab; typed close-tab; key 'keystroke "w" using command down'; sleep 4; both close-tab "key 'keystroke \"w\" using command down'; sleep 4"
open_page close-window; typed close-window; key 'keystroke "w" using {command down, shift down}'; sleep 4; asked close-window
osascript -e 'tell application "System Events" to tell (first process whose unix id is '"$pid"') to click (first menu item of menu 1 of menu bar item "File" of menu bar 1 whose name starts with "New Window")'; sleep 5; asked reopened; ./ax "$pid" state | head -60
click leave; sleep 2; shot reopened-text
