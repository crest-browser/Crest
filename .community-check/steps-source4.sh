# View Page Source in Chromium, the version that adds Quick Windows (2216): from the page's menu, typed, reloaded, moved to WebKit, asked for by a page, private, in a Quick Window and after a restart.
command_() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid)" -e 'repeat with m in menu bar items of menu bar 1' -e "if exists menu item \"$1\" of menu 1 of m then" -e "if not (enabled of menu item \"$1\" of menu 1 of m) then return \"GREY in \" & name of m" -e "click menu item \"$1\" of menu 1 of m" -e 'return "chose it in " & name of m' -e 'end if' -e 'end repeat' -e 'return "NOT IN A MENU"' -e 'end tell' 2>&1; }
to() { key 'keystroke "l" using command down'; sleep 1; key "keystroke \"$1\""; sleep 0.8; key 'key code 117'; sleep 0.4; [ -n "${2:-}" ] && shot "$2"; key 'key code 36'; sleep 6; }
say() { ./ax "$pid" state > /dev/null; sleep 1; echo "SAY $VERSION $1 | windows: $(osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get name of every window" 2>&1) | address: $(./ax "$pid" dump | grep -iE "address|omnibox" | grep -oE "view-source[^|(]*|127\.0\.0\.1:8810[^|(]*|file:[^|(]*" | sort -u | tr '\n' ';') | seen: $(./ax "$pid" state | grep -oE "view-source:[^|]{0,60}|green page|asks for source|<!doctype html>|localhost" | sort | uniq -c | tr -s ' \n' ' ') | menu: $(osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get name of every menu item of menu 1 of menu bar item \"Page\" of menu bar 1" 2>&1 | tr ',' '\n' | grep -E "Open Page in (WebKit|Chromium)" | tr '\n' ';')"; shot "$2"; }
source_() { ./pointer right ${1:-700 560}; sleep 1.5; ./ax "$pid" menu | grep -iE "source|inspect" | head -3; at=$(./ax "$pid" item "View Page Source" | head -1); [ -z "$at" ] && { echo "MISSING View Page Source"; key 'key code 53'; return; }; ./pointer click $at; sleep 6; }

wins() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get name of every window" 2>&1; }
menu_() { ./ax "$pid" menu | grep -E "$1" | sort -u | tr -s ' \n' ' '; }
whole() { screencapture -x "out/$1.png"; }
spot() { ./ax "$pid" state > /dev/null; sleep 1; p=$(./ax "$pid" find "$1" | tail -1); set -- $p; [ -n "$p" ] && echo "$1 $(echo "$2 + ${off:-190}" | bc)"; }
outside() { open -a "$app" "http://127.0.0.1:8810/$1"; sleep 8; at=$(spot "$1 page"); echo "$1 at $at, windows: $(wins)"; }
launch source4
osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get name of every menu item of menu 1 of menu bar item \"Spaces\" of menu bar 1" 2>&1 | cut -c1-600
to 127.0.0.1:8810/green; echo "ENGINE on the page: $(menu_ 'Open Page in|Translation Toolbar|Translate Page')"; source_
say "1 source tab" 31-source; echo "ENGINE on the source: $(menu_ 'Open Page in|Translation Toolbar|Translate Page')"
echo "MOVE $(command_ "Open Page in WebKit")"; echo "TRANSLATE $(command_ "Show Translation Toolbar")"; sleep 3; say "1 after choosing both" 32-after
row=$(./ax "$pid" dump | grep -iE "view-source" | grep -oE "\([0-9., ]+\)" | head -4 | tr '\n' ' '); echo "rows $row"
click "Site Controls" || ./ax "$pid" dump | grep -iE "site.?control" | head -5; sleep 2; ./ax "$pid" state | grep -iE "engine|webkit|translate" | head; shot 33-site-controls; key 'key code 53'; sleep 1
to 127.0.0.1:8810/blue; key 'keystroke "[" using command down'; sleep 4; say "2 Back to the source" 34-back; key 'keystroke "]" using command down'; sleep 4; say "2 Forward" 35-forward; echo "ENGINE on the page again: $(menu_ 'Open Page in')"
echo "--- another app's link, a window open"; outside white; whole 40-quick; source_ "$at"; say "3 source from the Quick Window" 41-quick; whole 42-quick-whole
echo "--- the same, with the window on another Space"; key 'key code 53'; for s in "Next Space" "Show Next Space"; do r=$(command_ "$s"); echo "$s: $r"; case "$r" in chose*) break ;; esac; done; sleep 3; whole 43-other-space
outside blue; source_ "$at"; say "4 source from the Quick Window" 44-space; whole 45-space-whole
echo "--- a popup of a page"; key 'keystroke "t" using command down'; sleep 2; to 127.0.0.1:8810/signin; click "open popup"; sleep 5; whole 46-popup; off=60 at=$(off=250 spot "/popup"); echo "popup at $at"; source_ "$at"; say "5 source from the popup" 47-popup; whole 48-popup-whole
echo "--- private Quick Window"; echo "$(command_ "New Private Window")"; sleep 6; to 127.0.0.1:8810/white; echo "$(command_ "New Quick Window")"; sleep 4; key 'keystroke "127.0.0.1:8810/green"'; sleep 1; key 'key code 36'; sleep 6; at=$(spot "green page"); echo "at $at, $(wins)"; whole 50-private; source_ "$at"; say "6 source from it" 51-private; whole 52-private-whole
echo "--- every window closed"; for n in 1 2 3 4 5 6 7 8 9; do w="$(wins)"; [ -z "$w" ] && break; r=$(command_ "Close Window"); case "$r" in chose*) ;; *) key 'keystroke "w" using {command down, shift down}' ;; esac; sleep 2; done; echo "left: $(wins)"
outside green; whole 60-alone; source_ "$at"; sleep 3; say "7 source with no window open" 61-alone; whole 62-alone-whole
tr '\n' ';' < web.log | cut -c1-600; echo; ls "$HOME/Library/Logs/DiagnosticReports" 2>/dev/null | grep -i crest
kill $pid; ls out; exit 0
