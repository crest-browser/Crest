osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to true'; sleep 1
customize
over 700 200; wheel 650 600 -350; shot e20-scroll1
wheel 650 600 -350; shot e21-scroll2
wheel 650 600 -450; shot e22-scroll3
over 432 600; shot e22b-hover-action
wheel 650 600 -3000; shot e23-scroll4
wheel 650 600 9000
over 237 26; shot e12-hover-group
at 237 9; over 700 600; shot e24-group-picked
at 120 26; over 700 600; shot e25-button-picked
at 167 26; over 700 600; shot e26-room-picked
at 140 740; over 700 600; shot e05-widgets
at 100 836; over 700 600; shot e06-spaces
at 60 107; over 700 600; shot e07-extensions
at 648 200 2; over 700 600; shot p1-topbar
at 864 200 2; over 700 600; shot p2-tabstrip
at 432 360 2; over 700 600; shot p3-icons
at 648 360 2; over 700 600; shot p4-bottom
at 864 360 2; over 700 600; shot p5-minimal
at 432 200 2; over 700 600; shot p6-sidebar
se "set size of window 1 to {900, 760}"; sleep 2; W=900; H=760; shot s1-narrow
