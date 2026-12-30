tab() { key 'keystroke "t" using command down'; sleep 3; key "keystroke \"127.0.0.1:8810/$1\""; sleep 1; key 'key code 36'; sleep 5; }
at() { s=$(python3 -c "import time;print(($1-time.time())%60)"); sleep "$s"; }
ret() { key 'key code 36'; sleep 2; }
esc() { key 'key code 53'; sleep 2; }
sheet() { shot "$1"; echo "SHEETS $VERSION mac $name $1"; ./ax "$pid" sheets; }
launch one; tab ask
click "Show alert"; sheet alert; esc; sheet alert-escape; ret
click "Risky file"; sleep 1; sheet risky; esc; sleep 2; shot risky-escape
click "Slow file"; sleep 3; key 'keystroke "q" using command down'; sleep 3; sheet quit; esc; sheet quit-escape; key 'keystroke "q" using command down'; sleep 3; click Quit; sleep 4; kill -0 $pid && echo "RUNNING after Quit" || echo "QUIT"
launch gone; at 20; tab "timed?n=B&at=47&mail=1"; tab "timed?n=A&at=45"; at 52; sheet gone-first; at 59; sheet gone-left; ret; sheet gone-after; esc
launch over; at 20; tab "timed?n=A&at=45&mail=1"; tab "timed?n=B&at=47"; at 50; sheet over-first; at 59; sheet over-left; ret; sheet over-after; esc
launch hidden; tab "timed?n=A&at=45"; key 'keystroke "m" using command down'; sleep 2; at 50; sheet hidden
launch paper; tab paper.command; read -r x y w h <<< "$(osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get {position, size} of window 1" | tr -d ',')"
for i in 1 2 3 4 5 6; do ./pointer move $((x + w * (55 + i) / 100)) $((y + h * (70 + i * 3) / 100)); sleep 0.3; done; shot paper; ./pointer right $((x + w * 60 / 100)) $((y + h * 50 / 100)); sleep 2; ./ax "$pid" menu | head -30; shot paper-menu
