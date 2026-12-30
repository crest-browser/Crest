tab() { key 'keystroke "t" using command down'; sleep 3; key "keystroke \"127.0.0.1:8810/$1\""; sleep 1; key 'key code 36'; sleep 5; }
ret() { key 'key code 36'; sleep 2; }
esc() { key 'key code 53'; sleep 2; }
sheet() { shot "$1"; echo "SHEETS $VERSION mac $name $1"; ./ax "$pid" sheets; }
hud() { for i in 1 2 3 4 5 6; do ./pointer move $((x + w * (60 + i) / 100)) $((y + h * (78 + i * 2) / 100)); sleep 0.3; done; ./pointer click $((x + w * 656 / 1000)) $((y + h * 914 / 1000)); sleep 3; }
launch paper; tab paper.command; read -r x y w h <<< "$(osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get {position, size} of window 1" | tr -d ',')"
hud; sheet paper; esc; sheet paper-escape; hud; click Download; sleep 3; sheet paper-saved; ls -l ~/Downloads | tail -4
tab ask; click "Risky file"; sleep 1; sheet risky; ret; sleep 2; shot risky-saved; ls -l ~/Downloads | tail -4
