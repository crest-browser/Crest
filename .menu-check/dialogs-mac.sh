at() { s=$(python3 -c "import time;print(($1-time.time())%60)"); sleep "$s"; }
esc() { key 'key code 53'; sleep 2; }
hud() { for i in 1 2 3 4 5 6; do ./pointer move $((x + w * (60 + i) / 100)) $((y + h * (78 + i * 2) / 100)); sleep 0.3; done; ./pointer click $((x + w * 656 / 1000)) $((y + h * 914 / 1000)); sleep 3; }
ret() { key 'key code 36'; sleep 2; }
tab() { key 'keystroke "t" using command down'; sleep 3; key "keystroke \"127.0.0.1:8810/$1\""; sleep 1; key 'key code 36'; sleep 5; }
sheet() { shot "$1"; echo "SHEETS $VERSION mac $name $1"; ./ax "$pid" sheets; }
launch one; tab ask
click "Show alert"; sheet alert; esc; sheet alert-escape; ret
click "Risky file"; sleep 1; sheet risky; esc; sleep 2; shot risky-escape
click "Slow file"; sleep 3; key 'keystroke "q" using command down'; sleep 3; sheet quit; esc; sheet quit-escape; key 'keystroke "q" using command down'; sleep 3; click Quit; sleep 4; kill -0 $pid && echo "RUNNING after Quit" || echo "QUIT"
launch gone; at 20; tab "timed?n=B&at=47&mail=1"; tab "timed?n=A&at=45"; at 52; sheet gone-first; at 59; sheet gone-left; ret; sheet gone-after; esc
launch two; tab ask
click "Show confirm"; sheet confirm; ret; click "Show prompt"; sheet prompt; key 'keystroke "blue"'; ret; click "Mail link"; sheet mail; esc
click "Sign-in link"; sheet signin; key 'keystroke "made-up"'; key 'key code 48'; key 'keystroke "words"'; ret; sleep 2; shot signed-in
