osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to true'; sleep 1
customize
at 140 66; over 700 830; shot e01-address
at 100 300; over 700 830; shot e02-tabs
at 110 210; over 700 830; shot e03-pins
at 237 26; over 700 830; shot e04-navgroup
at 100 740; over 700 830; shot e05-widgets
at 140 836; over 700 830; shot e06-spaces
at 30 107; over 700 830; shot e07-extensions
at 289 430; over 700 830; shot e08-region
key 'key code 53'; over 700 830; shot e09-after-escape
over 140 66; shot e10-hover-address
over 640 200; shot e11-hover-preset
over 432 558; shot e12-hover-tile
hold 140 66 160 400; shot e13-carry-in; drop 160 400; shot e14-dropped
at 1067 58; shot e15-undone
hold 140 66 650 500; shot e16-carry-tray; drop 650 500; over 700 830; shot e17-removed
at 1182 58; shot e18-reset-question
key 'key code 53'; over 700 830; shot e19-after
wheel 650 600 -500; shot e20-scroll1
wheel 650 600 -500; shot e21-scroll2
wheel 650 600 -700; shot e22-scroll3
wheel 650 600 -3000; shot e23-scroll4
wheel 650 600 9000
at 648 200 2; over 700 830; shot p1-topbar
at 864 200 2; over 700 830; shot p2-tabstrip
at 432 360 2; over 700 830; shot p3-icons
at 648 360 2; over 700 830; shot p4-bottom
at 864 360 2; over 700 830; shot p5-minimal
at 432 200 2; over 700 830; shot p6-sidebar
at 1285 58 2; shot x1-done
key 'keystroke "," using command down'; sleep 2; shot x2-settings-dark
