tab() { key 'keystroke "t" using command down'; sleep 3; key "keystroke \"127.0.0.1:8810/$1\""; sleep 1; key 'key code 36'; sleep 5; }
at() { s=$(python3 -c "import time;print(($1-time.time())%60)"); sleep "$s"; }
ret() { key 'key code 36'; sleep 2; }
esc() { key 'key code 53'; sleep 2; }
said() { echo "TITLE $VERSION mac $name $1: $(./ax "$pid" find "$2" | head -1)"; }
sheet() { shot "$1"; echo "SHEETS $VERSION mac $name $1"; ./ax "$pid" sheets; }
launch one; tab ask
click "Show alert"; sheet alert; esc; sheet alert-escape; ret
click "Show confirm"; sheet confirm; ret; click "Show confirm"; esc
click "Show prompt"; sheet prompt; key 'keystroke "blue"'; ret; click "Show prompt"; esc
click "Mail link"; sheet mail; esc
click "Sign-in link"; sheet signin; key 'keystroke "made-up"'; key 'key code 48'; key 'keystroke "words"'; ret; sleep 2; shot signed-in
launch two; tab ask
click "Risky file"; sheet risky; esc; sleep 2; shot risky-escape
click "Words field"; key 'keystroke "x"'; click "Other page"; sheet leave; esc; sheet leave-escape; click "Stay on Page"; click "Other page"; click "Leave Page"; sleep 3; shot left
tab ask; click "Slow file"; sleep 3; sheet slow; key 'keystroke "q" using command down'; sleep 3; sheet quit; esc; sheet quit-escape; kill -0 $pid && echo "RUNNING yes"; key 'keystroke "q" using command down'; sleep 3; ret; sleep 3; kill -0 $pid && echo "RUNNING after Quit" || echo "QUIT"
launch queue; at 20; tab "timed?n=A&at=45"; tab "timed?n=B&at=47"; at 53; sheet both; ret; sheet both-next; ret; sheet both-done
launch gone; at 20; tab "timed?n=B&at=47&mail=1"; tab "timed?n=A&at=45"; at 52; sheet gone-first; at 58; sheet gone-left; ret; sheet gone-after; esc
launch windows; at 10; tab "timed?n=A&at=45"; key 'keystroke "n" using command down'; sleep 3; tab "timed?n=B&at=45"; at 52; sheet windows; ret; sheet windows-next; ret
launch paper; tab paper.command; read -r x y w h <<< "$(osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get {position, size} of window 1" | tr -d ',')"; ./pointer move $((x + w * 60 / 100)) $((y + h * 80 / 100)); sleep 1; ./pointer move $((x + w * 61 / 100)) $((y + h * 81 / 100)); sleep 1; shot paper
