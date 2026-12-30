start menus; tab links; shot links
nth 0 right; menu link
nth 1 double 36; nth 1 right 36; menu selection
nth 2 right; menu field
nth 2 double; nth 2 right; menu misspelled
nth 3 right; menu mail
nth 4 right; menu image
nth 5 right; menu video
spot right 65 90; menu background
echo "R choose New Tab"; nth 0 right; row "$(./ax "$pid" menu | grep -oE 'Open (Link )?in New (Tab|Window)[^|]*' | head -1 | sed 's/ *$//')"; shot new-tab; ./ax "$pid" state | grep -E "Window|SELECTED" | sed 's/^/R /' | head -8
sidetab links; echo "R choose Peek"; nth 0 right; row "Open Link in Peek"; asks peek; spot right 50 60; menu in-peek; esc; esc
sidetab links; echo "R choose Split View"; nth 0 right; row "Open Link in Split View"; shot split; ./ax "$pid" state | grep -E "Window|SELECTED" | sed 's/^/R /' | head -8
echo "R in a Quick Window"; key 'keystroke "n" using {command down, option down, shift down}'; sleep 4; key 'keystroke "http://127.0.0.1:8810/links"'; sleep 1; key 'key code 36'; sleep 6; shot quick; spot right 50 18; menu quick-link; spot right 50 18; row "Open Link in New Quick Window"; shot quick-two
stop
