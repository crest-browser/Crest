esc() { key 'key code 53'; sleep 1; key 'key code 53'; sleep 1; }
Q=88
customize; at 648 200 2; at 1290 108 2; at 80 161 5; shot n1-page
at 640 26 2; shot n2-address-field; esc
key 'keystroke "t" using command down'; sleep 1.5; shot n3-newtab-centered; esc
customize; at 640 26 2; wheel 1150 650 -3000; at 1045 665 1.5; over 700 700; shot n4-setting; at 1290 108 2
at 640 26 2; shot n5-address-centered; esc; shot n6-closed
key 'keystroke "l" using command down'; sleep 1.5; shot n7-location-key; esc
key 'keystroke "t" using command down'; sleep 1.5; shot n8-newtab
