# View Page Source in Chromium: from the page's menu, typed, reloaded, moved to WebKit, asked for by a page, private, in a Quick Window and after a restart.
command_() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid)" -e 'repeat with m in menu bar items of menu bar 1' -e "if exists menu item \"$1\" of menu 1 of m then" -e "if not (enabled of menu item \"$1\" of menu 1 of m) then return \"GREY in \" & name of m" -e "click menu item \"$1\" of menu 1 of m" -e 'return "chose it in " & name of m' -e 'end if' -e 'end repeat' -e 'return "NOT IN A MENU"' -e 'end tell' 2>&1; }
to() { key 'keystroke "l" using command down'; sleep 1; key "keystroke \"$1\""; sleep 0.8; key 'key code 117'; sleep 0.4; [ -n "${2:-}" ] && shot "$2"; key 'key code 36'; sleep 6; }
say() { ./ax "$pid" state > /dev/null; sleep 1; echo "SAY $VERSION $1 | windows: $(osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get name of every window" 2>&1) | address: $(./ax "$pid" dump | grep -iE "address|omnibox" | grep -oE "view-source[^|(]*|127\.0\.0\.1:8810[^|(]*|file:[^|(]*" | sort -u | tr '\n' ';') | seen: $(./ax "$pid" state | grep -oE "view-source:[^|]{0,60}|green page|asks for source|<!doctype html>|localhost" | sort | uniq -c | tr -s ' \n' ' ') | menu: $(osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get name of every menu item of menu 1 of menu bar item \"Page\" of menu bar 1" 2>&1 | tr ',' '\n' | grep -E "Open Page in (WebKit|Chromium)" | tr '\n' ';')"; shot "$2"; }
source_() { ./pointer right ${1:-700 560}; sleep 1.5; ./ax "$pid" menu | grep -iE "source|inspect" | head -3; at=$(./ax "$pid" item "View Page Source" | head -1); [ -z "$at" ] && { echo "MISSING View Page Source"; key 'key code 53'; return; }; ./pointer click $at; sleep 6; }
launch source2
to "view-source:http://127.0.0.1:8810/white"; say "1 typed source of white" 11-white-source
to 127.0.0.1:8810/white; say "1 then the page itself" 11-white-page; key 'keystroke "[" using command down'; sleep 4; say "1 Back" 11-back; key 'keystroke "]" using command down'; sleep 4; say "1 Forward" 11-forward
to 127.0.0.1:8810/blue; source_; say "2 source of blue" 12-blue-source
at=$(./ax "$pid" find "/green" | head -1); echo "link in the source at $at"; [ -n "$at" ] && { ./pointer click $at; sleep 4; say "2 pressed a link in the source" 12-link; }
key 'keystroke "t" using command down'; sleep 2; to 127.0.0.1:8810/src; say "3 before a page asks" 13-ask
for b in "open source" "open file" "open green"; do click "$b"; sleep 4; say "3 pressed $b" "13-$(echo $b | tr ' ' '-')"; done
echo "HISTORY $(command_ "Show History")"; sleep 3; shot 14-history; key 'key code 53'
to "view-source:http://127.0.0.1:8810/white"; say "4 source shown before quitting" 15-before-quit
launch source2; sleep 5; say "4 after a restart" 15-after-restart
open -a "$app" "http://127.0.0.1:8810/green"; sleep 8; say "5 a link from another app" 16-outside
p=$(./ax "$pid" find "green page" | tail -1); echo "heading at $p"; [ -n "$p" ] && source_ "$p"; say "5 View Page Source in the Quick Window" 16-outside-source; screencapture -x out/16-whole.png
kill $pid; ls out; exit 0
