# Search provider chips while typing (2268): do the chips and the pill at the end of the field go away and come back?
for t in press blink; do swiftc -O -o $t "$here/$t.swift" || exit 1; done
launch chips; page red; ready() { se 'set frontmost to true' >/dev/null; ./press esc 500 esc 700; }
layout() { se "click menu item \"$1\" of menu 1 of menu item \"Layout\" of menu \"View\" of menu bar 1"; sleep 2.5; }
area() { ./ax "$pid" dump | grep "|$1|" | head -1 | sed -E 's/.*\(([0-9.-]+), ([0-9.-]+), ([0-9.-]+), ([0-9.-]+)\)$/\1 \2 \3 \4/' | awk -v x=$X -v y=$Y 'NF==4{printf "%d,%d,%d,%d", $1-x, $2-y, $3, $4}'; }
focus() { ./ax "$pid" focus; }
at() { # at <name> <keys that open the field>: finds the chips and the pill, then types with the movie running
  ready; ./press $2 900 cmd+a delete 300 y 90 o 90 u 1500; screencapture -x "out/$1-you.png"; strip=$(area command-palette-provider-chips); pill=$(area command-palette-provider-offer); echo "AT $1 chips $strip pill $pill | $(focus)"
  [ -z "$strip" ] && { echo "WRONG $1 no chips"; ./ax "$pid" dump | grep -i palette | head; return; }; : "${pill:=$strip}"
  ready; ./press $2 900 cmd+a delete 600; record "$1" 22
  ./press g 110 o 110 o 110 g 110 l 110 e 500 delete 110 delete 110 delete 110 delete 110 delete 110 delete 500 y 110 o 110 u 110 t 110 u 110 b 110 e 500 delete 60 delete 60 delete 60 delete 60 delete 60 delete 60 delete 400 \
    r 60 e 60 d 60 d 60 i 60 t 500 delete 60 delete 60 delete 60 delete 60 delete 60 delete 400 y 30 o 30 u 30 t 30 u 30 b 30 e 500 cmd+a g 400 cmd+a y 400 cmd+a h 110 e 110 l 110 l 110 o 500
  wait $recorder; ./blink "$PWD/out/$1.mov" "$PWD/out/$1" chips $strip pill $pill; }
layout "Sidebar"; at card cmd+t; layout "Top Bar"; at bar cmd+l; at topcard cmd+t
echo "--- what keys do"
say() { echo "SAY $VERSION $1 | field $(focus) | pill $(area command-palette-provider-offer) | chips $(area command-palette-provider-chips)"; screencapture -x "out/$2.png"; }
ready; ./press cmd+l 900 cmd+a delete 300 y 20 t 5 tab 900; say "1 yt and Tab at once" 1-tab; ./press h 90 i 900; say "1 then hi" 1-hi; ./press delete 60 delete 60 delete 900; say "1 deleted back out" 1-out
ready; ./press cmd+l 900 cmd+a delete 300 y 90 o 90 u 900 cmd+a x 15; screencapture -x out/2-fast.png; sleep 1; say "2 replaced by x" 2-replaced
ready; ./press cmd+l 900 cmd+a delete 300 y 90 o 90 u 900 left 400; say "3 caret moved" 3-left; ./press right 400; say "3 caret back at the end" 3-right
ready; ./press cmd+l 900 cmd+a delete 300 y 90 o 90 u 900 opt+e 600; say "4 an accent being composed" 4-compose; ./press e 900; say "4 accent typed" 4-accent
ready; ./press cmd+l 900 cmd+a delete 300 y 90 o 90 u 900; say "5 the chip before the click" 5-before; at=$(./ax "$pid" find command-palette-provider-chip-youtube | head -1); [ -n "$at" ] && ./pointer click $at; sleep 1; say "5 chip clicked at $at" 5-chip
ready; ./press cmd+l 900 cmd+a delete 300 y 90 o 90 u 900; ./press b 5; [ -n "$at" ] && ./pointer click $at; sleep 1; say "6 chip clicked right after a key" 6-race
ready; ./press cmd+l 900 cmd+a delete 300 y 90 o 90 u 900; field=$(area command-palette-field); echo "field $field"; record escape 4; ./press esc; sleep 2; say "7 after Escape" 7-escape; wait $recorder; ./blink "$PWD/out/escape.mov" "$PWD/out/escape" frames 0,0,$WW,200 1 3
ready; key 'keystroke "n" using {command down, shift down}'; sleep 5; ./press cmd+l 900 y 90 o 90 u 900; say "8 private window" 8-private
echo "ENDED still running: $(ps -o pid= -p "$pid")"; ls ~/Library/Logs/DiagnosticReports 2>/dev/null | grep -i crest; kill $pid; ls out | wc -l; exit 0
