. "$here/spaces.sh"; spaces peek; page big; state 0-start; ./ax "$pid" dump | grep -iE "\|note|reading|tab-" | cut -c1-150 | head -20
at() { ./ax "$pid" find "$1" | head -1; }
peek() { ./pointer peek $((X+WW/2+100)) $((Y+HH/2)); sleep 4; }
open_="peek-open-selected-space"
echo "--- Command held, then a click"; peek; state 1-peek; p=$(at $open_); echo "button $p"
record keep 6; (./pointer cmd $p 2500 1) & sleep 1.6; shot 2-command-held; wait $!; for i in 1 2 3; do shot "3-closing-$i"; done; wait $recorder; state 4-kept-behind
echo "--- plain click"; peek; ./pointer click $(at $open_); sleep 4; state 5-plain; key 'keystroke "w" using command down'; sleep 3; state 5b-back
echo "--- middle click"; peek; ./pointer middle $(at $open_); sleep 4; state 6-middle
echo "--- two fast Command clicks"; peek; ./pointer cmd $(at $open_) 300 2; sleep 4; state 7-twice
echo "--- another Space, Command held"; peek; ./pointer click $(at peek-space-picker); sleep 1.5; shot 8-picker; ./ax "$pid" menu | head -12
to=$(./ax "$pid" dump | grep "AXMenuItem" | grep -iE "client|side|personal|home" | head -1 | sed -E 's/.*\|([^|]+) \(.*/\1/'); echo "to $to"; q=$(./ax "$pid" item "$to" | head -1); echo "item $q"
record other 6; [ -n "$q" ] && ./pointer cmd $q 700 1; for i in 1 2 3 4; do shot "9-other-$i"; done; wait $recorder; state 10-other-space; key 'keystroke "2" using control down'; sleep 4; state 11-in-other-space; key 'keystroke "1" using control down'; sleep 3
echo "--- close button and Escape still work"; peek; click peek-close-control; sleep 3; state 12-closed
echo "--- sidebar hidden"; key 'keystroke "s" using command down'; sleep 3; peek; record hidden 5; ./pointer cmd $(at $open_) 500 1; wait $recorder; state 13-sidebar-hidden; key 'keystroke "s" using command down'; sleep 2
echo "--- calm"; defaults write com.apple.universalaccess reduceMotion -bool true; killall cfprefsd; sleep 3; ./motion; peek; ./pointer cmd $(at $open_) 500 1; sleep 3; state 14-calm
ps -p $pid | tail -1; kill $pid; ls out; exit 0
