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
for n in 1 2 3; do ./pointer click $s1; sleep 0.6; once split "$s2" ""; ./pointer click $s1; sleep 0.6; once split-typed "$s2" exam; done
echo "--- Quick Window, plain clicks first"; open -a "$app" "http://127.0.0.1:8123/p6"; sleep 6; screencapture -x out/quick.png
at=$(./ax "$pid" find "Write here" | head -1); qx=${at%% *}; qy=${at##* }; qy=${qy%.*}; echo "box at $qx $qy"; : > page.log
for d in 0 -100 -60 -30 -15 15 30 60; do ./pointer click $qx $((qy + d)); echo "  plain, $d points from the middle | $(told)"; done
./pointer click $qx $qy; sleep 0.5; ./pointer click $qx $qy; echo "  plain, twice in the middle | $(told)"; screencapture -x out/quick-plain.png
qk() { osascript -e "tell application \"System Events\" to $1"; }
for n in 1 2 3; do for w in "" exam; do qk 'keystroke "l" using command down'; sleep 1; [ -n "$w" ] && qk "keystroke \"$w\""; sleep 0.8; [ $n = 1 ] && screencapture -x "out/quick-$w-open.png"; : > page.log; ./pointer click $qx $qy; sleep 0.8; qk 'keystroke "a"'; sleep 0.4; echo "  address '$w' $n | $(told) | $(edits)"; [ $n = 1 ] && screencapture -x "out/quick-$w-after.png"; ./pointer click $qx $qy; echo "      second click | $(told)"; done; done
kill $pages; ls "$HOME/Library/Logs/DiagnosticReports" 2>/dev/null | grep -i crest; kill $pid; exit 0
