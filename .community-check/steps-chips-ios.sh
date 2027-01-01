# Search provider chips while typing on iPhone and iPad (2268).
for t in press blink; do [ -x $t ] || swiftc -O -o $t "$here/$t.swift" || exit 1; done
see() { echo "STATE $VERSION $kind $1"; ./ax "$sim" state | grep -iE "text:|youtube|search" | head -12; xcrun simctl io "$id" screenshot "out/$kind-$1.png" >/dev/null 2>&1; }
osascript -e 'tell application "Simulator" to activate'; sleep 2
win=$(./pointer windows | tr '\n' ' ' | grep -oE "[0-9]+ $sim Simulator 0 [{][^}]*[}]" | head -1); echo "WINDOW $win"; num=${win%% *}
side() { echo "$win" | grep -oE "$1 = \"?[0-9.-]+" | grep -oE "[0-9.-]+$"; }; wx=$(side X); wy=$(side Y); echo "window at $wx $wy"
area() { ./ax "$sim" dump | grep "|$1|" | head -1 | sed -E 's/.*\(([0-9.-]+), ([0-9.-]+), ([0-9.-]+), ([0-9.-]+)\)$/\1 \2 \3 \4/' | awk -v x=$wx -v y=$wy 'NF==4{printf "%d,%d,%d,%d", $1-x, $2-y, $3, $4}'; }
see 1-start; ./ax "$sim" dump | grep -iE "textfield|search|address|palette" | head -12
at=$(./ax "$sim" dump | grep -E "AXTextField|command-palette-field|start-page-search" | head -1 | sed -E 's/.*\(([0-9.-]+), ([0-9.-]+), ([0-9.-]+), ([0-9.-]+)\)$/\1 \2 \3 \4/' | awk 'NF==4{print $1+$3/2, $2+$4/2}'); echo "field at $at"
if [ -n "$at" ]; then ./pointer click $at; else click "New Tab"; sleep 2; f=$(./ax "$sim" dump | grep -E "AXTextField" | head -1); echo "after New Tab: $f"; fi; sleep 3; see 2-open
./press y 90 o 90 u 2000; see 3-you; strip=$(area command-palette-provider-chips); pill=$(area command-palette-provider-offer); echo "AT $kind chips $strip pill $pill"; : "${pill:=$strip}"
if [ -z "$strip" ]; then echo "WRONG $kind no chips"; ./ax "$sim" dump | grep -iE "palette|chip" | head; else
  ./press cmd+a delete 800; ./rec "$num" "$PWD/out/$kind-typing.mov" 20 & recorder=$!; sleep 1.5
  ./press g 130 o 130 o 130 g 130 l 130 e 500 delete 110 delete 110 delete 110 delete 110 delete 110 delete 500 y 130 o 130 u 130 t 130 u 130 b 130 e 500 delete 80 delete 80 delete 80 delete 80 delete 80 delete 80 delete 400 r 80 e 80 d 80 d 80 i 80 t 500 cmd+a y 400 cmd+a h 110 e 110 l 110 l 110 o 500
  wait $recorder; ./blink "$PWD/out/$kind-typing.mov" "$PWD/out/$kind" chips $strip pill $pill
  ./press cmd+a delete 300 y 90 o 90 u 1500; ./pointer click $(echo "$strip" | awk -F, -v x=$wx -v y=$wy '{print $1+x+24, $2+y+$4/2}'); sleep 2; see 4-chip; fi
