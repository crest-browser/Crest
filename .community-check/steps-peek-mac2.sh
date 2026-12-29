. "$here/spaces.sh"; spaces peek; page big
at() { ./ax "$pid" find "$1" | head -1; }
peek() { ./pointer peek $((X+WW/2+100)) $((Y+HH/2)); sleep 4; }
o=peek-open-selected-space
echo "--- a plain close, for comparison"; peek; p=$(at peek-close-control); record close 4; ./pointer click $p; wait $recorder
for i in 1 2 3; do echo "--- kept behind $i"; peek; p=$(at $o); record "behind-$i" 5; python3 -c 'import time;print("CLICK",time.time())'; ./pointer cmd $p 400 1; wait $recorder; done
echo "--- a middle click"; peek; p=$(at $o); record middle 4; ./pointer middle $p; wait $recorder
state 1-end; kill $pid; ls out; exit 0
