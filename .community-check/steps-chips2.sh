# Search provider chips (2268): leftovers after leaving a provider at once, after Right Arrow fills a row's address, and a click on a chip.
for t in press blink; do swiftc -O -o $t "$here/$t.swift" || exit 1; done
launch chips2; page green; page red; ready() { se 'set frontmost to true' >/dev/null; ./press esc 500 esc 700; }
area() { ./ax "$pid" dump | grep "|$1|" | head -1 | sed -E 's/.*\(([0-9.-]+), ([0-9.-]+), ([0-9.-]+), ([0-9.-]+)\)$/\1 \2 \3 \4/' | awk -v x=$X -v y=$Y 'NF==4{printf "%d,%d,%d,%d", $1-x, $2-y, $3, $4}'; }
say() { echo "SAY $VERSION $1 | field $(./ax "$pid" focus) | pill $(area command-palette-provider-offer) | chips $(area command-palette-provider-chips)"; screencapture -x "out/$2.png"; }
se "click menu item \"Top Bar\" of menu 1 of menu item \"Layout\" of menu \"View\" of menu bar 1"; sleep 2.5
for n in 1 2 3; do ready; ./press cmd+l 900 cmd+a delete 300 y 90 t 900; record leave$n 4; ./press tab 3 delete; sleep 2; say "leave at once $n" leave$n-end; wait $recorder; ./blink "$PWD/out/leave$n.mov" "$PWD/out/leave$n" frames 391,0,754,88 0.6 3.5; done
ready; ./press cmd+l 900 cmd+a delete 300 g 900 down 500; say "row chosen" fill-row; record fill 4; ./press right; sleep 2; say "address filled" fill-end; wait $recorder; ./blink "$PWD/out/fill.mov" "$PWD/out/fill" frames 391,0,754,88 0.6 3.5
ready; ./press cmd+l 900 cmd+a delete 300 y 90 o 90 u 900; ./ax "$pid" dump | grep -i "provider-chip"; at=$(./ax "$pid" dump | grep "provider-chip-" | head -1 | sed -E 's/.*\(([0-9.-]+), ([0-9.-]+), ([0-9.-]+), ([0-9.-]+)\)$/\1 \2 \3 \4/' | awk 'NF==4{print $1+$3/2, $2+$4/2}'); : "${at:=497 126}"
./pointer click $at; sleep 1; say "chip clicked at $at" click; ./press h 90 i 900; say "then hi" click-hi
ready; ./press cmd+l 900 cmd+a delete 300 y 90 o 90 u 900 opt+e 600; ./pointer click $at; sleep 1; say "chip clicked while composing" click-compose
ready; ./press cmd+l 900 cmd+a delete 300 y 90 o 90 u 900; ./press b 3; ./pointer click $at; sleep 1; say "chip clicked right after a key" click-race
echo "ENDED still running: $(ps -o pid= -p "$pid")"; ls ~/Library/Logs/DiagnosticReports 2>/dev/null | grep -i crest; kill $pid; exit 0
