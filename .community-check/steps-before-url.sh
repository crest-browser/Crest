. "$here/spaces.sh"; spaces url
item() { ./ax "$pid" item "$1" | head -1; }
./pointer click 99 175; sleep 7; ./pointer right 99 175; sleep 1.5; q=$(item "Edit Tab"); echo "edit $q"; ./pointer click $q; sleep 1.5; shot 1-menu-before; ./ax "$pid" menu | head -40
kill $pid; exit 0
