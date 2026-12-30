: > web.log; python3 "$here/server.py" web.log & sleep 1
gone() { for _ in $(seq 150); do kill -0 "$pid" 2>/dev/null || { echo "  quit"; pid=; return; }; sleep 0.1; done; echo "  STILL RUNNING"; }
shows() { ./ax "$pid" state >/dev/null; sleep 1; echo "SHOWS $VERSION $name $1: $(./ax "$pid" dump | grep -oE "Page [a-z]+[0-9]+|Entries [0-9]+[a-z ]*" | sort | uniq -c | tr '\n' ';')"; echo "  windows $(osascript -e 'tell application "System Events" to get name of windows of (first process whose unix id is '"$pid"')' 2>&1)"; echo "  asked $(tr '\n' ' ' < web.log | sed 's/asked //g')"; : > web.log; }
open_tab() { key 'keystroke "t" using command down'; sleep 2; key "keystroke \"127.0.0.1:8123/$1/1\""; key 'key code 36'; sleep 4; ./ax "$pid" state > /dev/null; sleep 1; }
next() { click "Next page"; sleep 2; ./ax "$pid" state >/dev/null; }
back() { key 'keystroke "[" using command down'; sleep 3; }
rclick() { at=$(./ax "$pid" find "$1" | sed -n "${2:-1}p"); [ -z "$at" ] && { echo "MISSING $1"; return; }; ./pointer right $at; sleep 2; }
start() { launch "$1"; open_tab a; next; next; open_tab b; open_tab c; shows opened; }
front() { osascript -e 'tell application "System Events" to tell (first process whose unix id is '"$pid"') to set frontmost to true'; }
page1() { open_tab a; next; next; back; sleep 1; : > web.log; }
bar() { front; sleep 1; echo "BAR $VERSION $name $1"; ./ax "$pid" bar; }
case "$PART" in
tabs)
start hist; click "Page a3"; sleep 3; shows a-again; back; shows a-back; shot back
rclick "Page a2"; menu row; row "Duplicate Tab"; sleep 4; shows copy; back; shows copy-back; shot copy
rclick "Page c1"; row "Unload Tab"; sleep 2; click "Page c1"; sleep 4; shows unloaded-again
click "Page b1"; sleep 2; next; rclick "Page b2"; row "Unload Tab"; sleep 3; shows b-unloaded; shot unloaded; click "Page b2"; sleep 4; shows b-again; back; shows b-back
start links; ./ax "$pid" state >/dev/null; at=$(./ax "$pid" find "Next page" | head -1); ./pointer right $at; sleep 2; menu link; shot link-menu; row "Open Link in Split View"; sleep 4; shows split; shot split
start closing; key 'keystroke "w" using command down'; sleep 3; shows closed; key 'keystroke "t" using {command down, shift down}'; sleep 4; shows reopened; click "Page a3"; sleep 3; key 'keystroke "w" using command down'; sleep 3; key 'keystroke "t" using {command down, shift down}'; sleep 4; shows a-reopened; back; shows a-reopened-back
start quit; click "Page a3"; sleep 2; key 'keystroke "q" using command down'; gone; KEEP=1 launch quit; shows relaunched; shot relaunched; click "Page a3"; sleep 4; shows a; back; shows a-back
start killed; click "Page a3"; sleep 2; next; sleep 2; kill -9 "$pid"; gone; KEEP=1 launch killed; shot killed; shows relaunched; click "Page a4"; sleep 4; shows a; back; shows a-back
;;
bars)
export SHOWCASE=1; launch bars; bar start; page1; bar page; key 'keystroke "t" using command down'; sleep 2; bar palette; key 'key code 53'
key 'keystroke "n" using command down'; sleep 4; bar new-window; key 'keystroke "w" using {command down, shift down}'; sleep 2
key 'keystroke "n" using {command down, shift down}'; sleep 4; bar private; shot private; key 'keystroke "w" using {command down, shift down}'; sleep 2
key 'keystroke "n" using {command down, option down, shift down}'; sleep 4; bar quick; shot quick; key 'keystroke "w" using command down'; sleep 2
key 'keystroke "," using command down'; sleep 4; bar settings; key 'keystroke "w" using command down'; sleep 2
unset SHOWCASE; launch bars-plain; bar plain; shot plain
;;
menus)
export SHOWCASE=1
# sm
menubar() { osascript -e 'tell application "System Events" to tell (first process whose unix id is '"$pid"') to set frontmost to true' -e 'tell application "System Events" to tell (first process whose unix id is '"$pid"') to click menu item "Customize Layout…" of menu 1 of menu item "Layout" of menu "View" of menu bar 1'; sleep 3; }
launch sm-hidden; menubar; ./pointer click 384 560; sleep 2; shot editor; state editor
./pointer click 1607 579; sleep 2; shot toggled;
click "Done"; sleep 2; state hidden; ./pointer move 384 560; sleep 1; shot hidden; ./pointer move 384 556; sleep 1; ./ax "$pid" dump | grep -A1 -B1 "Space actions"; click "Space actions"; menu hidden; shot hidden-menu; row "New Folder"; state folder; shot hidden-folder

# g2

bg() { at=$(./ax "$pid" find "Sidebar background" | sed -n "${1:-1}p"); [ -z "$at" ] && { echo "MISSING background"; return; }; ./pointer right $at; sleep 2; }
rclick() { at=$(./ax "$pid" find "$1" | sed -n "1p"); [ -z "$at" ] && { echo "MISSING $1"; return; }; ./pointer right $at; sleep 2; }
launch g2-bg; ./ax "$pid" dump | grep "Sidebar background"; bg; menu plain; shot bg; row "Edit Space…"; state edit; shot bg-edit
launch g2-bg-collapse; bg; row "Collapse All Folders"; state a; bg; menu again
launch g2-bg-new; bg; row "New Space…"; state a; shot bg-new
launch g2-bg-sub; bg; row "New Sub-Space"; state a; shot bg-sub
launch g2-bg-layout; bg; row "Customize Layout…"; state a; shot bg-layout
launch g2-bg-private; key 'keystroke "n" using {command down, shift down}'; sleep 4; bg; menu private; shot bg-private
launch g2-bg-blank; key 'keystroke "n" using {command down, option down}'; sleep 4; bg; menu blank; shot bg-blank
launch g2-bg-manager; click "Show Spaces"; sleep 2; bg 1; menu card; shot bg-card; row "Edit Space…"; state a; shot bg-card-edit
launch g2-bg-manager-new; click "Show Spaces"; sleep 2; bg 2; row "New Space…"; state a; shot bg-card-new
launch g2-lib; rclick "library-button"; menu a; shot lib; row "Archive"; state archive; shot lib-archive; rclick "library-button"; row "History"; state history; rclick "library-button"; row "Downloads"; state downloads
launch g2-quick; key 'keystroke "n" using {command down, option down, shift down}'; sleep 4; state open; click "Choose Destination Space"; menu a; shot quick
key 'key code 53'; sleep 1; key 'keystroke "example.com"'; key 'key code 36'; sleep 6; state page; click "Choose Destination Space"; row "$(./ax "$pid" menu | sed -n 's/^  \[on \] \(.*\) | .*/\1/p' | tail -1)"; sleep 2; state moved; shot quick-moved
launch g2-peek; key 'keystroke "t" using command down'; sleep 2; key 'keystroke "example.com"'; key 'key code 36'; sleep 7; at=$(./ax "$pid" find "Learn more" | head -1); [ -z "$at" ] && at=$(./ax "$pid" find "More information..." | head -1); echo "link $at"; ./pointer shift $at; sleep 6; shot peek; state peek; click "Choose Destination Space"; menu a; shot peek-menu; row "$(./ax "$pid" menu | sed -n 's/^  \[on \] \(.*\) | .*/\1/p' | tail -1)"; sleep 3; state moved; shot peek-moved

# g5

rclick() { at=$(./ax "$pid" find "$1" | sed -n "${2:-1}p"); [ -z "$at" ] && { echo "MISSING $1"; return; }; ./pointer right $at; sleep 2; }
lib() { rclick "library-button"; row "$1"; sleep 1; }
rowlike() { row "$(./ax "$pid" menu | sed -n 's/^  \[on \] \(.*\) | .*/\1/p' | grep "^$1" | head -1)"; }
walkpage() { key 'keystroke "example.com"'; key 'key code 36'; sleep 7; ./ax "$pid" state >/dev/null; sleep 2; click "Learn more"; sleep 6; }
page() { key 'keystroke "t" using command down'; sleep 2; key 'keystroke "example.com"'; key 'key code 36'; sleep 7; ./ax "$pid" state >/dev/null; sleep 2; }
controls() { page; click "Site Controls"; sleep 2; }
last() { row "$(./ax "$pid" menu | sed -n 's/^  \[on \] \(.*\) | .*/\1/p' | tail -1)"; }
settings() { key 'keystroke "," using command down'; sleep 4; }
spacepage() { click "Show Spaces"; sleep 3; click "space-board-settings" 2; sleep 3; }
launch g5-page; spacepage; state space; shot page; click "space-settings-menu"; menu a; shot page-menu; row "Rename"; sleep 1; state rename; click "space-settings-menu"; row "Edit Crest…"; sleep 1; state crest; click "space-settings-menu"; row "Move Up"; sleep 1; state up; click "space-settings-menu"; menu b; row "Artwork Credits"; sleep 1; state credits; shot credits
launch g5-sub; spacepage; click "space-settings-menu"; row "New Sub-Space"; sleep 3; state added; shot sub; ./ax "$pid" dump | grep space-group; click "space-settings-menu"; menu a; shot sub-menu; rowlike "Separate"; sleep 1; state separate; shot separate
launch g5-delete; spacepage; click "space-settings-menu"; rowlike "Delete"; sleep 1; state a; shot delete
launch g5-join; spacepage; click "space-settings-menu"; at=$(./ax "$pid" item "Make Sub-Space of" | head -1); ./pointer click $at; sleep 2; menu a; shot join; row "Work"; sleep 1; state a; shot join-ask
launch g5-lock; spacepage; click "space-settings-menu"; row "Lock Space"; sleep 2; click "space-settings-menu"; menu a; state a; shot lock
launch g5-keys; settings; click "Shortcuts"; sleep 2; ./ax "$pid" dump | grep -i "actions for" | head -12; click "Actions for Back"; menu a; shot keys; row "Clear Shortcut"; sleep 1; state cleared; click "Actions for Back"; menu b; row "Reset to Default"; sleep 1; state reset; click "Actions for Back"; row "Repeat While Held"; sleep 1; click "Actions for Back"; menu c
launch g5-board; click "Show Spaces"; sleep 3; ./ax "$pid" dump | grep -i "board\|Move Space" | head; rclick "Move Space"; menu a; shot board; row "Rename"; sleep 2; state rename; shot board-rename

# k5

rclick() { at=$(./ax "$pid" find "$1" | sed -n "${2:-1}p"); [ -z "$at" ] && { echo "MISSING $1"; return; }; ./pointer right $at; sleep 2; }
lib() { rclick "library-button"; row "$1"; sleep 1; }
rowlike() { row "$(./ax "$pid" menu | sed -n 's/^  \[on \] \(.*\) | .*/\1/p' | grep "^$1" | head -1)"; }
walkpage() { key 'keystroke "example.com"'; key 'key code 36'; sleep 7; ./ax "$pid" state >/dev/null; sleep 2; click "Learn more"; sleep 6; }
page() { key 'keystroke "t" using command down'; sleep 2; key 'keystroke "example.com"'; key 'key code 36'; sleep 7; ./ax "$pid" state >/dev/null; sleep 2; }
controls() { page; click "Site Controls"; sleep 2; }
last() { row "$(./ax "$pid" menu | sed -n 's/^  \[on \] \(.*\) | .*/\1/p' | tail -1)"; }
settings() { key 'keystroke "," using command down'; sleep 4; }
spacepage() { click "Show Spaces"; sleep 3; click "space-board-settings" 2; sleep 3; }
launch k5-crest; spacepage; click "space-settings-menu"; row "New Sub-Space"; sleep 3; rclick "Personal 2"; menu a; shot crest; rowlike "Separate"; sleep 1; state a; shot crest-separate
launch k5-numbers; settings; click "Shortcuts"; sleep 2; click "Search shortcuts"; key 'keystroke "tab"'; sleep 2; ./ax "$pid" dump | grep "Actions for"; at=$(./ax "$pid" dump | grep "Actions for" | grep -iE "tab 1|through|number|1 " | head -1 | sed 's/.*Actions for \([^|]*\)|.*/\1/'); echo "ROW $at"; shot numbers-list; click "Actions for $at"; menu a; at=$(./ax "$pid" item "Change One Number" | head -1); [ -n "$at" ] && ./pointer click $at; sleep 2; menu sub; shot numbers
launch k5-site; controls; click "site-control-permissions"; sleep 1; click "site-permission-camera"; row "Block"; sleep 1; key 'key code 53'; key 'key code 53'; settings; click "Privacy"; sleep 3; ./ax "$pid" dump | grep -iE "menubutton|remove data|permission" | head -40; shot site-page; click "Block"; menu a; shot site; row "Allow"; sleep 1; state allowed; click "Allow"; row "Ask Again"; sleep 1; state asked; shot site-asked

# g6

rclick() { at=$(./ax "$pid" find "$1" | sed -n "${2:-1}p"); [ -z "$at" ] && { echo "MISSING $1"; return; }; ./pointer right $at; sleep 2; }
lib() { rclick "library-button"; row "$1"; sleep 1; }
rowlike() { row "$(./ax "$pid" menu | sed -n 's/^  \[on \] \(.*\) | .*/\1/p' | grep "^$1" | head -1)"; }
walkpage() { key 'keystroke "example.com"'; key 'key code 36'; sleep 7; ./ax "$pid" state >/dev/null; sleep 2; click "Learn more"; sleep 6; }
page() { key 'keystroke "t" using command down'; sleep 2; key 'keystroke "example.com"'; key 'key code 36'; sleep 7; ./ax "$pid" state >/dev/null; sleep 2; }
controls() { page; click "Site Controls"; sleep 2; }
last() { row "$(./ax "$pid" menu | sed -n 's/^  \[on \] \(.*\) | .*/\1/p' | tail -1)"; }
settings() { key 'keystroke "," using command down'; sleep 4; }
proc() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to $1"; }
dev() { page; proc 'click (first menu item of menu 1 of menu bar item "Develop" of menu bar 1 whose name contains "Developer Toolbar")'; sleep 2; }
splitdev() { key 'keystroke "l" using command down'; sleep 2; key 'keystroke "example.com"'; key 'key code 36'; sleep 7; ./ax "$pid" state >/dev/null; proc 'click (first menu item of menu 1 of menu bar item "Develop" of menu bar 1 whose name contains "Developer Toolbar")'; sleep 2; narrow 900; ./ax "$pid" dump | grep -iE "develop" | head; }
narrow() { proc "set size of window 1 to {${1:-820}, 760}"; sleep 2; }
view() { click "Viewport Preview"; }
launch g6-view; dev; ./ax "$pid" dump | grep -iE "develop|viewport|capture" | head -20; view; menu a; shot view; row "Phone — 390 × 844"; sleep 2; state phone; shot phone; view; menu b; row "Custom"; sleep 2; state custom; shot custom; key 'key code 53'; sleep 1; view; menu c; row "Normal — Preview Off"; sleep 2; view; menu d; shot normal
launch g6-tools; splitdev; shot narrow; click "Developer Tools"; menu a; shot tools; row "Copy Page Link"; sleep 1; state copied; echo "PASTE $(pbpaste)"; click "Developer Tools"; row "Capture"; sleep 2; state capture; shot capture; key 'key code 53'; sleep 1; click "Developer Tools"; at=$(./ax "$pid" item "Capture Window" | head -1); ./pointer click $at; sleep 2; menu sub; shot sub; row "Copy Full Page Capture"; sleep 3; state full; echo "CLIP $(osascript -e 'clipboard info')"; click "Developer Tools"; at=$(./ax "$pid" item "Capture Window" | head -1); ./pointer click $at; sleep 2; row "Capture in Portrait Mode"; sleep 4; state portrait; shot portrait
launch g6-inspect; splitdev; click "Developer Tools"; row "Toggle Console"; sleep 4; state console; shot console; click "Developer Tools"; row "Inspect Element"; sleep 3; shot elements
launch g6-quick; key 'keystroke "n" using {command down, option down, shift down}'; sleep 4; key 'keystroke "example.com"'; key 'key code 36'; sleep 8; proc 'click (first menu item of menu 1 of menu bar item "Develop" of menu bar 1 whose name contains "Developer Toolbar")'; sleep 2; shot quick; view; menu a; row "Phone — 390 × 844"; sleep 2; state phone; shot quick-phone; click "Developer Tools"; menu b; row "Copy Page Link"; sleep 1; state copied


rclick() { at=$(./ax "$pid" find "$1" | sed -n "${2:-1}p"); [ -z "$at" ] && { echo "MISSING $1"; return; }; ./pointer right $at; sleep 2; }
lib() { rclick "library-button"; row "$1"; sleep 1; }
rowlike() { row "$(./ax "$pid" menu | sed -n 's/^  \[on \] \(.*\) | .*/\1/p' | grep "^$1" | head -1)"; }
walkpage() { key 'keystroke "example.com"'; key 'key code 36'; sleep 7; ./ax "$pid" state >/dev/null; sleep 2; click "Learn more"; sleep 6; }
page() { key 'keystroke "t" using command down'; sleep 2; key 'keystroke "example.com"'; key 'key code 36'; sleep 7; ./ax "$pid" state >/dev/null; sleep 2; }
controls() { page; click "Site Controls"; sleep 2; }
last() { row "$(./ax "$pid" menu | sed -n 's/^  \[on \] \(.*\) | .*/\1/p' | tail -1)"; }
settings() { key 'keystroke "," using command down'; sleep 4; }
spacepage() { click "Show Spaces"; sleep 3; click "space-board-settings" 2; sleep 3; }
work() { click "Show Spaces"; sleep 3; click "space-board-settings" 1; sleep 3; }
launch numbers; settings; click "Shortcuts"; sleep 2; ./pointer click 1100 173; sleep 1; key 'keystroke "Select Tab"'; sleep 2; click "Actions for Select Tab 1–9"; rowlike "Select Tab 3"; sleep 2; state picked; shot numbers-picked; key 'keystroke "8" using {command down, option down}'; sleep 2; state recorded; shot numbers-recorded; click "Actions for Select Tab 1–9"; menu after; shot numbers-after

launch rows; page1; rclick "Page a2"; menu tab; shot tab-menu; key 'key code 53'; rclick "Build the Browser"; menu folder; shot folder-menu; key 'key code 53'; at=$(./ax "$pid" find "Page a2" | tail -1); ./pointer right $at; sleep 2; menu pagebody; key 'key code 53'
click "Site Controls"; sleep 2; state controls; shot controls; key 'key code 53'; key 'keystroke "t" using command down'; sleep 2; key 'keystroke ">"'; sleep 2; state commands; shot commands
;;
h*)
# The About step again and again. When the page doesn't open or the state takes
# longer than a minute, say what the screen, Crest and the tool were doing.
export SHOWCASE=1
look() { echo "LOOK $1"; osascript -e 'tell application "System Events" to get name of first process whose frontmost is true'; shot "look-$1"; sample "$pid" 3 2>/dev/null | sed -n '/Call graph/,/Total number/p' | head -60; ps -A -o pid,etime,%cpu,command | grep -E "ax |osascript|SecurityAgent|UserNotif|loginwindow" | grep -v grep; }
for n in $(seq 10); do launch cmd; page1; out=$(./ax "$pid" find "Next page" | head -1); [ -z "$out" ] && look "nopage-$n"
  front; sleep 1; ./ax "$pid" press "Crest > About Crest"; sleep 4; kill -0 "$pid" || echo "CRASHED about"
  s=$SECONDS; ./ax "$pid" state > state.txt & tool=$!; for w in $(seq 120); do kill -0 $tool 2>/dev/null || break; sleep .5; done
  if kill -0 $tool 2>/dev/null; then echo "HUNG $n"; look "hung-$n"; sample $tool 3 2>/dev/null | sed -n '/Call graph/,/Total number/p' | head -40; wc -l state.txt; tail -5 state.txt; kill $tool; else echo "ROUND $n $VERSION: $((SECONDS-s)) s, $(wc -l < state.txt) lines, page $([ -n "$out" ] && echo open || echo missing), about $(grep -c 'Version 0.14' state.txt)"; fi
done
;;
k*)
export SHOWCASE=1
launch list; page1; front; ./ax "$pid" bar | grep "^  \[on \] [^>]" | sed -E 's/^  \[on \] (.*) \| [^|]*$/\1/' | grep -vE "Quit|^Edit > (Emoji|Start Dict|AutoFill|Substit|Transf|Speech|Spelling)|^Window > (Move|Fill|Center|Full|Zoom|Minimize|Bring|Remove)|^Help|^Crest > (Hide|Show All)" | sort -u > items.txt
shard=${PART#k}; while IFS= read -r item; do h=$(printf %s "$item" | cksum | cut -d' ' -f1); [ $((h % 4)) = "$shard" ] && echo "$item"; done < items.txt > mine.txt; wc -l items.txt mine.txt; cat items.txt
while IFS= read -r item <&3; do slug=$(printf %s "$item" | tr -cs 'A-Za-z0-9' '-' | cut -c1-60)
  launch cmd; page1; printf cleared | pbcopy; front; sleep 1; echo "COMMAND $VERSION $item"; ./ax "$pid" press "$item"; sleep 4; kill -0 "$pid" || echo "CRASHED $item"
  shows x; state "$slug"; echo "PASTE $(pbpaste | head -c 300 | tr '\n' ' ')"; shot "$slug"
done 3< mine.txt
;;
esac
