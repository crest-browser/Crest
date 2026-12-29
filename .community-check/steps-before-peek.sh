. "$here/spaces.sh"; spaces peek; page big; state 0-start
at() { ./ax "$pid" find "$1" | head -1; }
./pointer peek $((X+WW/2+100)) $((Y+HH/2)); sleep 4; state 1-peek-before; p=$(at peek-open-selected-space); echo "button $p"
(./pointer cmd $p 2500 1) & sleep 1.6; shot 2-command-held-before; wait $!; sleep 4; state 3-command-click-before
kill $pid; exit 0
