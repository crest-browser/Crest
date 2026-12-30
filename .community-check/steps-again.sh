# Command-L pressed again while the address is open (2241): the eight steps, with the address in four places. ONLYFIRST=1 runs step 1 alone, for main.
launch again; swiftc -O -o press "$here/press.swift" || exit 1
se "set position of window 1 to {40, 40}"; se "set size of window 1 to {1360, 860}"; X=40; Y=40; WW=1360; HH=860
: > page.log; python3 "$here/click/server.py" page.log & pages=$!; sleep 1; good=0; bad=0
layout() { se "click menu item \"$1\" of menu 1 of menu item \"Layout\" of menu \"View\" of menu bar 1"; sleep 2.5; }
got() { sleep 0.4; grep 'PAGE typed' page.log | sed 's/PAGE typed //' | tr -d '\n'; }
focus() { ./ax "$pid" focus; }
text() { focus | cut -d'|' -f3; }
inpage() { focus | grep -q '^AXTextArea|Write here|'; }
reset() { for i in 1 2 3; do ./pointer click $box; sleep 0.7; : > page.log; ./press z; sleep 0.4; [ "$(got)" = z ] && { : > page.log; return; }; done; echo "  RESET FAILED | $(focus)"; }
say() { # say <step> <right or not> <what was seen>
  if [ "$2" = yes ]; then good=$((good+1)); echo "  ok   $where $1 | $3"; else bad=$((bad+1)); echo "  WRONG $where $1 | $3"; screencapture -x "out/wrong-$where-${1// /-}.png"; fi; }
snap() { [ "$n" = 1 ] && screencapture -x "out/$where-$1.png"; }
field() { # field <step> <text>: the address holds exactly the text, and the page got nothing.
  sleep 0.6; f="$(focus)"; t="$(echo "$f" | cut -d'|' -f3)"; p="$(got)"; snap "$1"; [ "$t" = "$2" ] && [ -z "$p" ] && ! echo "$f" | grep -q 'Write here' && r=yes || r=no; say "$1 $n" $r "field '$t' page got '$p' [$(echo "$f" | cut -d'|' -f1,2)]"; }
one() { reset; ./press cmd+l 900 cmd+l 600; [ "$n" = 1 ] && { echo "       after the second Command-L: $(focus)"; screencapture -x "out/$where-1-selected.png"; }; ./press a 90 b 90 c; field 1 abc; }
steps() { for n in 1 2 3 4 5; do one; [ -n "${ONLYFIRST:-}" ] && continue
  reset; ./press cmd+l 900 n 90 e 90 w 90 s 700 cmd+l 500 x; field 2 x
  reset; printf none | pbcopy; ./press cmd+l 900; whole="$(text)"; ./press right 300 cmd+l 500 cmd+c; sleep 0.5; c="$(pbpaste)"; case "$c" in *127.0.0.1:8123/keys) r=yes ;; *) r=no ;; esac; snap 3; say "3 $n" $r "clipboard '$c' field '$whole'"
  reset; ./press cmd+l 900 cmd+l 600 esc 700; f="$(focus)"; ./press z; sleep 0.4; p="$(got)"; snap 4; [ "$p" = z ] && r=yes || r=no; say "4 $n" $r "page got '$p' [$f]"
  reset; ./press cmd+l 50 cmd+l 50 cmd+l 700 a 90 b 90 c; field 5 abc
  gap=$(echo "20 50 100 150 250" | cut -d' ' -f$n); reset; ./press cmd+l 900 esc $gap cmd+l 800 a 90 b 90 c; field "6 (${gap} ms)" abc
  reset; ./press cmd+l 900 cmd+l 600; case "$(focus)" in *"|command-palette-field"*) card=1 ;; *) card= ;; esac; : > page.log; ./pointer click $box; sleep 0.7; m=$(grep -c 'mousedown Write here' page.log); ./press z; sleep 0.4; p="$(got)"; snap 8; case "$m$p" in 1z) r=yes ;; 0z) [ -n "$card" ] && r=yes || r=no ;; *) r=no ;; esac; say "8 $n" $r "presses on the box $m, page got '$p'${card:+ (dimmed card: the first click only closes it)}"
  [ "$where" = quick ] && continue
  reset; ./press cmd+t; sleep 1; a="$(focus)"; snap 7-card; ./press cmd+t; sleep 1; ./press z; sleep 0.4; p="$(got)"; [ "$p" = z ] && r=yes || r=no; say "7 closes $n" $r "card had [$a], then the page got '$p'"
  reset; ./press cmd+t; sleep 1; ./press cmd+l; sleep 1; f="$(focus)"; snap 7-address; echo "$f" | cut -d'|' -f3 | grep -q '127.0.0.1:8123/keys' && r=yes || r=no; say "7 address $n" $r "[$f]"
done; }
key 'keystroke "t" using command down'; sleep 1.5; key 'keystroke "127.0.0.1:8123/keys"'; sleep 0.5; key 'key code 36'; sleep 5
for place in ${PLACES:-top:Top_Bar sidebar:Sidebar icons:Icons minimal:Minimal}; do place="${place//_/ }"; where=${place%%:*}; echo "--- $where"; ./press esc 700 esc 700; layout "${place#*:}"; ./ax "$pid" state > /dev/null; sleep 1; box="$(./ax "$pid" find "Write here" | head -1)"; box="$(echo "${box%% *} - 170" | bc) ${box##* }"; echo "box at $box, clear of the dimmed card"; steps; done
[ -n "${PLACES:-}" ] && { echo "ENDED: $good right, $bad wrong"; kill $pages $pid; exit 0; }
where=quick; echo "--- quick"; layout "Top Bar"; open -a "$app" "http://127.0.0.1:8123/keys"; sleep 6; ./ax "$pid" state > /dev/null; sleep 1
osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get {name, position, size} of every window"; ./ax "$pid" find "Write here"
at=$(osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get position of window 1" | tr -d ,); set -- $at; box="$(($1 + 260)) $(($2 + 504))"; echo "box at $box"; screencapture -x out/quick.png; steps
echo "ENDED: $good right, $bad wrong"; kill $pages; ls "$HOME/Library/Logs/DiagnosticReports" 2>/dev/null | grep -i crest; kill $pid; exit 0
