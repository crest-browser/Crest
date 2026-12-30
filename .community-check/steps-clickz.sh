# The first click into a page while the address is edited: the loading bar thread's script (click/), then a bottom bar, a Quick Window, Split View and a page that takes the keyboard by itself.
QUICKLOOK=1; launch click; root="$PWD"; mkdir -p clicks/.click-check; cp "$here"/click/* clicks/.click-check/
case "$VERSION" in *webkit*) engine=webkit ;; *) engine=chromium ;; esac
[ -n "${QUICKLOOK:-}" ] || ( cd clicks; RUNNER_TEMP="$PWD" ENGINE=$engine PID=$pid APP_PATH="$app" bash .click-check/run.sh 2>&1 | grep -v '^SHOT' ); for f in clicks/*.jpg; do cp "$f" "out/a-$(basename "$f")"; done
swiftc -O -o clicks/pointer clicks/.click-check/pointer.swift; cp ax clicks/; se "set position of window 1 to {40, 40}"; se "set size of window 1 to {1360, 860}"; sleep 1; se "click menu item \"Top Bar\" of menu 1 of menu item \"Layout\" of menu \"View\" of menu bar 1"; sleep 2; X=40; Y=40; WW=1360; HH=860; : > page.log; python3 clicks/.click-check/server.py page.log & pages=$!; sleep 1
told() { sleep 0.7; tr '\n' ';' < page.log; : > page.log; }
find_() { ./ax "$pid" state > /dev/null; sleep 1; ./ax "$pid" find "$1" | sed -n "${2:-1}p"; }
open_() { key 'keystroke "l" using command down'; sleep 1; }
esc() { key 'key code 53'; sleep 0.6; }
new() { key 'keystroke "t" using command down'; sleep 1.5; key "keystroke \"$1\""; sleep 0.5; key 'key code 36'; sleep ${2:-4}; }
layout() { se "click menu item \"$1\" of menu 1 of menu item \"Layout\" of menu \"View\" of menu bar 1"; sleep 2; }
edits() { ./ax "$pid" state | grep -E 'FOCUSED' | tr -s ' \n' ' ' | cut -c1-200; }
once() { # once <name> <point> <typed or empty>: one click on the page while the address is open, then a letter.
  open_; [ -n "$3" ] && { key "keystroke \"$3\""; sleep 0.9; }; [ "$n" = 1 ] && shot "$1-open"; : > page.log
  ./pointer click $2; sleep 0.8; osascript -e 'tell application "System Events" to keystroke "a"'; sleep 0.4; got="$(told)"; [ "$n" = 1 ] && shot "$1-after"
  case "$got" in *"mousedown Write here"*typed*) echo "  ok   $1 $n | $got" ;; *) echo "  LOST $1 $n | $got | $(edits)" ;; esac; esc; esc; }
echo "--- Split View"; layout "Top Bar"; new 127.0.0.1:8123/p4; new 127.0.0.1:8123/p5; ./ax "$pid" menu | grep -i split
for m in $(seq 1 14); do t=$(se "get name of menu bar item $m of menu bar 1"); se "click menu item \"Split With Next Tab\" of menu 1 of menu bar item $m of menu bar 1" | grep -qv "error" && { echo "split from $t"; break; }; done; sleep 3; shot split
s1=$(find_ "Write here" 1); s2="1116 ${s1##* }"; echo "boxes at $s1 and $s2"
half() { case "$got" in *"4 mousedown Write here"*"4 typed"*) echo "  ok   $1 | $got" ;; *"4 mousedown Write here"*"5 typed"*) echo "  WRONG HALF $1 | $got" ;; *) echo "  LOST $1 | $got" ;; esac; }
letter() { sleep ${wait:-0.8}; osascript -e 'tell application "System Events" to keystroke "a"'; sleep 0.4; got="$(told)"; }
bar() { ./ax "$pid" dump | grep -E 'address-display' | grep -oE '127[^|]*|/p[0-9]' | tr '\n' ' '; }
echo "active at the start: $(bar)"; ./ax "$pid" dump | grep -E 'address-display' | head -3 | cut -c1-170
for wait in 0.1 0.8 2; do for n in 1 2 3; do for w in "" exam; do ./pointer click $s1; sleep 0.8; before="$(bar)"; open_; [ -n "$w" ] && { key "keystroke \"$w\""; sleep 0.9; }; : > page.log; ./pointer click $s2; letter; half "address '$w', letter after $wait s, $n"; echo "       bar before: $before after: $(bar)"; [ $n$wait = 10.8 ] && shot "split-z$w"; done; done; done
echo "--- plain clicks between the halves"; for n in 1 2 3; do ./pointer click $s1; sleep 0.8; : > page.log; ./pointer click $s2; wait=0.8 letter; half "plain $n"; echo "       bar after: $(bar)"; done
wait=0.8; echo "--- double click and counting, one page"; new 127.0.0.1:8123/p7; bx=$(find_ "Press here"); bl=$(find_ "Follow here"); g="400 $(echo "${bl##* } + 80" | bc)"; echo "button $bx ground $g"
./pointer double $g; echo "  double click on a word, plain | $(told)"
for n in 1 2 3; do ./pointer click 1100 700; sleep 0.4; open_; : > page.log; ./pointer double $g; echo "  double click on a word, address open $n | $(told)"; done
./pointer double $bx; echo "  double click on the button, plain | $(told)"
for n in 1 2 3; do open_; : > page.log; ./pointer double $bx; echo "  double click on the button, address open $n | $(told)"; done
clicks_=0; for n in 1 2 3 4 5 6 7 8 9 10; do open_; [ $((n % 2)) = 0 ] && { key 'keystroke "exam"'; sleep 0.8; }; : > page.log; ./pointer click $bx; got="$(told)"; c=$(echo "$got" | grep -o ' click Press here' | wc -l); m=$(echo "$got" | grep -o ' mousedown Press here' | wc -l); clicks_=$((clicks_ + c)); echo "  one click $n: presses $m clicks $c"; done; echo "  ten single clicks gave $clicks_"
for n in 1 2 3; do open_; : > page.log; ./pointer press $bx 500; echo "  a slow press $n | $(told)"; done
./pointer hold 380 ${g##* } 900 ${g##* }; ./pointer release 900 ${g##* }; echo "  drag, plain | $(told)"
kill $pages; ls "$HOME/Library/Logs/DiagnosticReports" 2>/dev/null | grep -i crest; kill $pid; exit 0
