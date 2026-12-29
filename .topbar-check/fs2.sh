n=$(grep -n '^menu()' "$PWD/.topbar-check/more.sh" | cut -d: -f1)
# The Mac's own bash 3.2 can't source a process substitution.
head -$((n+1)) "$PWD/.topbar-check/more.sh" > "$RUNNER_TEMP/common.sh"; source "$RUNNER_TEMP/common.sh"
full() { key 'keystroke "f" using {command down, control down}'; sleep 4; X=0; Y=0; read -r W H < <(osascript -e 'tell application "Finder" to get bounds of window of desktop' | awk -F', ' '{print $3, $4}'); }
leave() { key 'keystroke "f" using {command down, control down}'; sleep 4; X=40; Y=40; W=1360; H=860; }
# Reach the top edge, come down to the bar, wait there, then go back to the page.
visit() { ./pointer glide 700 420 700 1; sleep 0.8; shot "$1-top"; ./pointer glide 700 4 700 "$2"; sleep 1.2; shot "$1-on-bar"; ./pointer glide 700 "$2" 700 500; sleep 1.2; shot "$1-back"; }
visits() { ./pointer glide 700 420 700 1; sleep 0.7; ./pointer glide 700 4 700 "$1"; sleep 1.2; ./pointer glide 700 "$1" 700 500; }
layout "Top Bar"; hides fs; full; away; filmof fs-bar visits 84
echo "PRESS THE PAGE"; for y in 70 90 120 140; do ./pointer glide 700 420 700 1; sleep 0.8; ./pointer glide 700 4 700 $y; ./pointer click 700 $y; sleep 0.8; echo "pressed at $y: $(title)"; ./pointer glide 700 $y 700 500; sleep 1.2; done; shot page-pressed
echo "QUICK"; for i in 1 2 3 4 5; do ./pointer glide 700 420 700 1; sleep 0.$((i*2-1)); ./pointer glide 700 30 700 420; sleep 1.3; shot "quick-$i"; done
echo "HALFWAY"; ./pointer glide 700 420 700 1; sleep 0.8; ./pointer glide 700 4 700 84; sleep 1; ./pointer glide 700 84 700 70; ./pointer glide 700 70 1200 88; sleep 1; shot along; ./pointer glide 1200 88 1200 500; sleep 1.2; shot along-back
echo "PEEK"; ./pointer optclick 560 72; sleep 2.5; ./pointer glide 700 420 700 1; sleep 0.8; ./pointer glide 700 4 700 84; sleep 1; shot peek; ./pointer glide 700 84 700 500; sleep 1.2; shot peek-back; ./pointer click 1650 78; sleep 1.2; shot peek-closed
menu "Hide Sidebar" View; ./pointer glide 700 420 1 420; sleep 0.9; ./pointer glide 1 420 100 1; sleep 0.9; shot float-top; ./pointer glide 100 30 900 500; sleep 1.5; shot float-back; menu "Show Sidebar" View; menu "Toggle Sidebar" View
echo "ADDRESS"; ./pointer glide 700 420 700 1; sleep 0.8; ./pointer glide 700 4 700 84; sleep 1; ./pointer click 700 84; sleep 1.2; shot address; ./pointer glide 700 84 700 800; ./pointer click 700 900; sleep 1.5; shot address-closed
leave; away; shot window-away; out; shot window-out; away; shot window-back
layout "Tab Strip"; hides strip; full; away; visit strip 100; leave
echo "PASS: the script ran to its end"; kill $pid; exit 0
