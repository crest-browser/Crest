sed -n '2,3p' "$here/steps-peek-mac.sh" > fns.sh; . "$here/spaces.sh"; spaces peek; page big; . ./fns.sh; o=peek-open-selected-space
echo "--- the hint with Command held"; peek; p=$(at $o); (./pointer cmd $p 4500 1) & sleep 3.5; shot 1-hint; wait $!; sleep 3; state 2-kept
echo "--- another Space"; for i in 1 2; do peek; ./pointer click $(at peek-space-picker); sleep 1.5
to=$(./ax "$pid" dump | grep "AXMenuItem" | grep -iE "client|side|personal|home" | head -1 | sed -E 's/.*\|([^|]+) \(.*/\1/'); q=$(./ax "$pid" item "$to" | head -1); echo "to $to at $q"; record "other-$i" 5; [ -n "$q" ] && ./pointer cmd $q 700 1; wait $recorder; state 3-other-$i; done
key 'keystroke "2" using control down'; sleep 4; state 4-in-other-space; key 'keystroke "1" using control down'; sleep 3
echo "--- same Space, plain click, close"; peek; record same 5; ./pointer cmd $(at $o) 500 1; wait $recorder; state 5-same; peek; ./pointer click $(at $o); sleep 4; state 6-plain; key 'keystroke "w" using command down'; sleep 3; peek; click peek-close-control; sleep 3; state 7-closed
ps -p $pid | tail -1; kill $pid; ls out; exit 0
