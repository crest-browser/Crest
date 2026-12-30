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
echo "--- suggestions listed"; new 127.0.0.1:8123/p3; b=$(find_ "Write here"); left="400 ${b##* }"; for n in 1 2 3; do once listed "$left" page; done
echo "--- Split View"; layout "Top Bar"; new 127.0.0.1:8123/p4; new 127.0.0.1:8123/p5; ./ax "$pid" menu | grep -i split
for m in $(seq 1 14); do t=$(se "get name of menu bar item $m of menu bar 1"); se "click menu item \"Split With Next Tab\" of menu 1 of menu bar item $m of menu bar 1" | grep -qv "error" && { echo "split from $t"; break; }; done; sleep 3; shot split
s1=$(find_ "Write here" 1); s2=$(find_ "Write here" 2); echo "boxes at $s1 and $s2"
for n in 1 2 3; do ./pointer click $s1; sleep 0.6; once split "$s2" ""; ./pointer click $s1; sleep 0.6; once split-typed "$s2" exam; done
echo "--- a page that takes the keyboard by itself"; seen=0
for n in 1 2 3; do for w in "" exam; do new 127.0.0.1:8810/take 0.8; key 'keystroke "l" using command down'; sleep 0.6; [ -n "$w" ] && key "keystroke \"$w\""; sleep 0.4; [ $n = 1 ] && shot "take-$w-before"; sleep 4; [ $n = 1 ] && shot "take-$w-after"; osascript -e 'tell application "System Events" to keystroke "z"'; sleep 0.6; echo "  take $n '$w' | $(edits) | $(grep 'SAY take' web.log | tail -n +$((seen + 1)) | sed 's/SAY take //' | tr '\n' ';')"; seen=$(grep -c 'SAY take' web.log); esc; esc; key 'keystroke "w" using command down'; sleep 1; done; done
echo "--- a bar at the bottom that holds the address"; swiftc -O -o ocr "$here/ocr.swift"
ocrtap() { screencapture -x now.png; f=$(./ocr now.png "$1"); [ -z "$f" ] && { echo "MISSING $1"; return 1; }; set -- $f; b=$(osascript -e 'tell application "Finder" to get bounds of window of desktop' | tr -d ,); set -- $1 $2 $b; ./pointer click $(awk -v x=$1 -v y=$2 -v w=$5 -v h=$6 'BEGIN{printf "%d %d", x*w, y*h}'); sleep 1.5; }
new 127.0.0.1:8123/p3; key 'keystroke "," using command down'; sleep 4; ./ax "$pid" state >/dev/null; click settings-layout; sleep 4; ocrtap "Bottom Bar"; sleep 1; screencapture -x out/bar-1.png
./ax "$pid" dump | grep -iE "address|layout-" | cut -c1-150 | head -40
(cd clicks; ./pointer hold 180 114 700 878; screencapture -x ../out/bar-2.png; ./pointer release 700 878); sleep 2; screencapture -x out/bar-3.png; ocrtap "Done"; sleep 2; key 'keystroke "w" using command down'; sleep 2; se 'set frontmost to true'; shot bar-4
b=$(find_ "Write here"); echo "box at $b"; for n in 1 2 3; do once bottom "$b" ""; once bottom-typed "$b" exam; done
echo "--- back to a top bar"; layout "Top Bar"; open_; shot back-to-top; echo "  Open Location: $(edits)"; esc; esc
echo "--- Quick Window"; open -a "$app" "http://127.0.0.1:8123/p6"; sleep 6; screencapture -x out/quick.png; osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get {name, position, size} of every window"
q=$(./ax "$pid" find "Write here" | head -1); ./ax "$pid" find "Write here"; ./ax "$pid" state | head -30
for n in 1 2 3; do for w in "" exam; do osascript -e 'tell application "System Events" to keystroke "l" using command down'; sleep 1; [ -n "$w" ] && osascript -e "tell application \"System Events\" to keystroke \"$w\""; sleep 0.8; [ $n = 1 ] && screencapture -x "out/quick-$w-open.png"; : > page.log; ./pointer click $q; sleep 0.8; osascript -e 'tell application "System Events" to keystroke "a"'; sleep 0.4; got="$(told)"; [ $n = 1 ] && screencapture -x "out/quick-$w-after.png"; case "$got" in *"mousedown Write here"*typed*) echo "  ok   quick '$w' $n | $got" ;; *) echo "  LOST quick '$w' $n | $got | $(edits)" ;; esac; ./pointer click $q; sleep 0.5; done; done
kill $pages; ls "$HOME/Library/Logs/DiagnosticReports" 2>/dev/null | grep -i crest; kill $pid; ls out; exit 0
