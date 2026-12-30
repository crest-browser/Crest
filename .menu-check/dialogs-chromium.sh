at() { s=$(python3 -c "import time;print(($1-time.time())%60)"); sleep "$s"; }
esc() { key 'key code 53'; sleep 2; }
hud() { for i in 1 2 3 4 5 6; do ./pointer move $((x + w * (60 + i) / 100)) $((y + h * (78 + i * 2) / 100)); sleep 0.3; done; ./pointer click $((x + w * 656 / 1000)) $((y + h * 914 / 1000)); sleep 3; }
ret() { key 'key code 36'; sleep 2; }
tab() { key 'keystroke "t" using command down'; sleep 3; key "keystroke \"127.0.0.1:8810/$1\""; sleep 1; key 'key code 36'; sleep 5; }
sheet() { shot "$1"; echo "SHEETS $VERSION chromium $name $1"; ./ax "$pid" sheets; }
launch one; tab ask
click "Show alert"; sheet alert; esc; sheet alert-escape; [ $VERSION = base ] && ret
click "Show confirm"; sheet confirm; ret; click "Show confirm"; esc
click "Show prompt"; sheet prompt; key 'keystroke "blue"'; ret
click "Mail link"; sheet mail; esc; sheet mail-escape
click "Risky file"; sleep 1; sheet risky; esc; sleep 1; sheet risky-escape
click "Words field"; key 'keystroke "x"'; click "Other page"; sheet leave; esc; sheet leave-escape; [ $VERSION = base ] && click "Stay on Page"
click "Sign-in link"; [ $VERSION = x ] || sheet leave-again; click "Leave Page"; sleep 3; sheet signin; key 'keystroke "made-up"'; key 'key code 48'; key 'keystroke "words"'; ret; sleep 2; shot signed-in
launch queue; at 20; tab "timed?n=A&at=45"; tab "timed?n=B&at=47&mail=1&stay=1"; at 53; sheet both; ret; sheet both-next; esc; sheet both-done
