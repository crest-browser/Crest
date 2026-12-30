# View Page Source in Chromium: from the page's menu, typed, reloaded, moved to WebKit, asked for by a page, private, in a Quick Window and after a restart.
command_() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid)" -e 'repeat with m in menu bar items of menu bar 1' -e "if exists menu item \"$1\" of menu 1 of m then" -e "if not (enabled of menu item \"$1\" of menu 1 of m) then return \"GREY in \" & name of m" -e "click menu item \"$1\" of menu 1 of m" -e 'return "chose it in " & name of m' -e 'end if' -e 'end repeat' -e 'return "NOT IN A MENU"' -e 'end tell' 2>&1; }
to() { key 'keystroke "l" using command down'; sleep 1; key "keystroke \"$1\""; sleep 0.8; key 'key code 117'; sleep 0.4; [ -n "${2:-}" ] && shot "$2"; key 'key code 36'; sleep 6; }
say() { ./ax "$pid" state > /dev/null; sleep 1; echo "SAY $VERSION $1 | windows: $(osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get name of every window" 2>&1) | address: $(./ax "$pid" dump | grep -iE "address|omnibox" | grep -oE "view-source[^|(]*|127\.0\.0\.1:8810[^|(]*|file:[^|(]*" | sort -u | tr '\n' ';') | seen: $(./ax "$pid" state | grep -oE "view-source:[^|]{0,60}|green page|asks for source|<!doctype html>|localhost" | sort | uniq -c | tr -s ' \n' ' ') | menu: $(osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get name of every menu item of menu 1 of menu bar item \"Page\" of menu bar 1" 2>&1 | tr ',' '\n' | grep -E "Open Page in (WebKit|Chromium)" | tr '\n' ';')"; shot "$2"; }
source_() { ./pointer right ${1:-700 560}; sleep 1.5; ./ax "$pid" menu | grep -iE "source|inspect" | head -3; at=$(./ax "$pid" item "View Page Source" | head -1); [ -z "$at" ] && { echo "MISSING View Page Source"; key 'key code 53'; return; }; ./pointer click $at; sleep 6; }
launch source
to 127.0.0.1:8810/green; say "1 a page" 01-page; source_; say "2 View Page Source" 02-source
key 'keystroke "r" using command down'; sleep 5; say "3 reload" 03-reload
echo "TRANSLATE $(command_ "Show Translation Toolbar")"; sleep 2; shot 03-translate
echo "MOVE $(command_ "Open Page in WebKit")"; sleep 8; say "4 Open Page in WebKit on source" 04-to-webkit; sleep 5; say "4 five seconds on" 04-later
key 'keystroke "t" using command down'; sleep 2; key 'keystroke "view-source:127"'; sleep 1; shot 05-half-typed; key 'key code 53'; sleep 1
key 'keystroke "t" using command down'; sleep 2; to "view-source:http://127.0.0.1:8810/green" 05-typed; say "5 typed" 05-typed-open
to 127.0.0.1:8810/green; say "6 the page itself, from its source" 06-page; key 'keystroke "[" using command down'; sleep 4; say "6 Back to the source" 06-back
key 'keystroke "t" using command down'; sleep 2; to 127.0.0.1:8810/src; say "7 before a page asks" 07-ask
for b in "plain source link" "blank source link" "file source link" "open source" "open file" "open green"; do
  click "$b"; sleep 4; say "7 pressed $b" "07-$(echo $b | tr ' ' '-')"; [ "$b" = "plain source link" ] && to 127.0.0.1:8810/src
  at=$(./ax "$pid" find "$b" | head -1); case "$b" in *link) [ -n "$at" ] && { ./pointer cmd $at 200 1; sleep 4; say "7 Command-clicked $b" "07-cmd-$(echo $b | tr ' ' '-')"; } ;; esac
done
echo "PRIVATE $(command_ "New Private Window")"; sleep 6; to 127.0.0.1:8810/green; source_; say "8 private" 08-private
echo "QUICK $(command_ "New Quick Window")"; sleep 5; key 'keystroke "127.0.0.1:8810/green"'; sleep 1; key 'key code 36'; sleep 6; shot 09-quick; source_ "660 430"; say "9 Quick Window" 09-quick-source
launch source; say "10 after a restart" 10-restart
kill $pid; ls out; exit 0
