. "$here/spaces.sh"; spaces url
item() { ./ax "$pid" item "$1" | head -1; }
row() { case "$1" in pin) echo 99 175 ;; *) ./ax "$pid" find "$1" | awk '$1<350' | head -1 ;; esac; }
menu() { p=$(row "$1"); echo "row $1 at $p"; [ -n "$p" ] || return 1; ./pointer right $p; sleep 1.5; q=$(item "Edit Tab"); [ -n "$q" ] || { echo "NO Edit Tab"; ./ax "$pid" menu | head -12; key 'key code 53'; return 1; }; ./pointer click $q; sleep 1.5; }
edit() { menu "$1" || return 1; [ -n "${2:-}" ] && shot "$2"; q=$(item "Edit URL…"); [ -n "$q" ] || { echo "MISSING Edit URL"; ./ax "$pid" menu | head -30; key 'key code 53'; key 'key code 53'; return 1; }; ./pointer click $q; sleep 2; echo "FIELD $(./ax "$pid" state | grep 'text:')"; }
type_() { key 'keystroke "a" using command down'; sleep 0.3; key "keystroke \"$1\""; sleep 0.6; }
enter() { key 'key code 36'; sleep 1.2; }
notice() { ./ax "$pid" state | grep -iE "couldn|try again|address" | head -4 | sed 's/^/NOTICE /'; }
echo "--- every row"; ./ax "$pid" state | head -40; ./ax "$pid" dump | grep -iE "pin|tab-" | cut -c1-150 | head -24
T=pin; ./pointer click 99 175; sleep 7; state 1-pin
echo "--- a loaded pin"; edit $T 2-menu; shot 3-field; type_ "127.0.0.1:8810/green"; shot 4-typed; enter; state 5-saved; edit $T; key 'key code 53'; sleep 1; state 6-escape
menu $T; q=$(item "Return to Saved URL"); echo "return $q"; [ -n "$q" ] && ./pointer click $q; sleep 5; state 7-returned
try() { edit $T || return; type_ "$1"; enter; notice; shot "$2"; sleep 5; edit $T; echo "AFTER typing [$1]"; key 'key code 53'; sleep 1; }
echo "--- refused text"; try "new meeting" 8-search; try "https://name:word@example.org/" 9-user; try "javascript:alert(1)" 10-script; try " " 11-blank
echo "--- odd spellings"; try "example.org" 12-host; try "https:\\\\\\\\example.org/x" 13-backslash; try "HTTPS://Example.org" 14-capitals; menu $T; q=$(item "Return to Saved URL"); [ -n "$q" ] && ./pointer click $q; sleep 6; state 15-capitals-returned; menu $T; ./ax "$pid" menu | grep -iE "saved url|current url"; key 'key code 53'; key 'key code 53'
echo "--- a tab saved from the list"; page blue; ./pointer right $(row blue); sleep 1.5; ./ax "$pid" menu | head -30; q=$(item "Save Tab"); if [ -n "$q" ]; then ./pointer click $q; else key 'key code 53'; fi; sleep 2; edit blue 16-saved-menu; shot 17-saved-field; type_ "127.0.0.1:8810/white"; enter; state 18-saved-tab
echo "--- a second window"; key 'keystroke "n" using command down'; sleep 5; screencapture -x out/19-second.png
echo "--- a new start keeps it"; kill $pid; sleep 6; spaces url; state 20-restarted; edit $T; key 'key code 53'
ps -p $pid | tail -1; kill $pid; ls out; exit 0
