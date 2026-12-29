. "$here/spaces.sh"; spaces url
item() { ./ax "$pid" item "$1" | head -1; }
row() { case "$1" in pin) echo 99 175 ;; *) ./ax "$pid" find "$1" | awk '$1<350' | head -1 ;; esac; }
menu() { p=$(row "$1"); echo "row $1 at $p"; [ -n "$p" ] || return 1; ./pointer right $p; sleep 1.5; q=$(item "Edit Tab"); [ -n "$q" ] || { echo "NO Edit Tab"; ./ax "$pid" menu | head -12; key 'key code 53'; return 1; }; ./pointer click $q; sleep 1.5; }
edit() { menu "$1" || return 1; [ -n "${2:-}" ] && shot "$2"; q=$(item "Edit URL…"); [ -n "$q" ] || { echo "MISSING Edit URL"; ./ax "$pid" menu | head -30; key 'key code 53'; key 'key code 53'; return 1; }; ./pointer click $q; sleep 2; echo "FIELD $(./ax "$pid" state | grep 'text:')"; }
type_() { key 'keystroke "a" using command down'; sleep 0.3; key "keystroke \"$1\""; sleep 0.6; }
enter() { key 'key code 36'; sleep 1.2; }
notice() { ./ax "$pid" state | grep -iE "couldn|try again|address" | head -4 | sed 's/^/NOTICE /'; }
echo "--- a saved tab in a folder, its page not loaded"; edit SwiftUI 1-saved-menu; shot 2-saved-field; type_ "example.org"; enter; state 3-unloaded-follows; r=$(row example.org); echo "renamed row $r"; [ -n "$r" ] && ./pointer click $r; sleep 7; state 4-opened; menu "Example Domain" && { ./ax "$pid" menu | grep -iE "saved url|current url"; key 'key code 53'; key 'key code 53'; }
echo "--- an address with a user name says nothing useful"; edit "Example Domain"; type_ "new meeting"; enter; shot 5-refused
echo "--- the tab strip"; key 'keystroke "," using command down'; sleep 4; click settings-layout; sleep 5; click "Tab Strip" || click tabStrip; sleep 4; click Done; sleep 4; state 6-strip; ./ax "$pid" dump | grep -E "tab-|pin" | cut -c1-140 | head -20
chip() { ./ax "$pid" dump | grep -E "AXButton\|.*(Example Domain|Apple)" | sed -E 's/.*\(([0-9.]+), ([0-9.]+), ([0-9.]+), ([0-9.]+)\).*/\1 \2 \3 \4/' | awk '$2<200 {print $1+$3/2, $2+$4/2}' | head -1; }
c=$(chip); echo "chip $c"; if [ -n "$c" ]; then ./pointer right $c; sleep 1.5; shot 7-chip-menu; q=$(item "Edit Tab"); [ -n "$q" ] && ./pointer click $q; sleep 1.5; q=$(item "Edit URL…"); [ -n "$q" ] && ./pointer click $q; sleep 2; shot 8-chip-field; echo "FIELD $(./ax "$pid" state | grep 'text:')"; type_ "127.0.0.1:8810/green"; enter; shot 9-chip-saved; fi
ps -p $pid | tail -1; kill $pid; ls out; exit 0
