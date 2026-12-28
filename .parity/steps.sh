esc() { key 'key code 53'; sleep 1; key 'key code 53'; sleep 1; }
newtab() { key 'keystroke "t" using command down'; sleep 1.5; }
customize; at 648 200 2; shot m0-editor; at 1290 105 2; se 'get name of every window'
over 700 600; shot m1-window
at 120 200 3; shot m2-tab
at 640 26 2; shot m3-address-default; esc
newtab; shot m4-newtab-default; esc
customize; at 640 26 2; wheel 1150 650 -3000; shot m5-settings
