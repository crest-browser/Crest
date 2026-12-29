sed -n '2,8p' "$here/steps-url-mac2.sh" > fns.sh; . "$here/spaces.sh"; spaces url; . ./fns.sh
echo "--- refused text stays in the field and says why"; edit SwiftUI; type_ "new meeting"; enter; state 1-refused; ./ax "$pid" state | grep -iE "website address|text:"
key 'keystroke "s"'; sleep 0.6; state 2-typing-clears-it; type_ "https://name:pass@example.org/"; enter; state 3-user-name; type_ "example.org"; enter; state 4-put-right
echo "--- odd spellings"; r=$(row example.org); ./pointer click $r; sleep 7; for t in 'HTTPS://Example.org' 'https:\\\\example.org/x'; do edit "Example Domain"; type_ "$t"; enter; edit "Example Domain"; key 'key code 53'; sleep 1; done; state 5-odd
menu "Example Domain" && { ./ax "$pid" menu | grep -iE "saved url|current url"; key 'key code 53'; key 'key code 53'; }
echo "--- Escape keeps it"; edit "Example Domain"; type_ "127.0.0.1:8810/green"; key 'key code 53'; sleep 1; edit "Example Domain"; key 'key code 53'
echo "--- a pinned tile"; edit pin; type_ "nothing here"; enter; shot 6-pin-refused; type_ "127.0.0.1:8810/green"; enter; state 7-pin-saved
ps -p $pid | tail -1; kill $pid; ls out; exit 0
