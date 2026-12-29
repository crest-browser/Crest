# Where the saved address field takes the focus by itself: a row in a folder, a
# pinned tile over a page, and the icon picker's search from the same tile.
sed -n '1,8p' "$here/steps-url-ios.sh" > fns.sh; . ./fns.sh
swiftc -O -o ocr "$here/ocr.swift"
if [ $kind = iPhone ]; then W=402; H=874; pt() { echo $((759+$1)) $((138+$2)); }; else W=820; H=1180; pt() { python3 -c "print(815+$1*.7627, 151+$2*.7627)"; }; fi
where() { for t in 1 2 3 4; do xcrun simctl io "$id" screenshot now.png >/dev/null 2>&1; f=$(./ocr now.png "$1"); [ -n "$f" ] && { pt $(echo $f | awk -v w=$W -v h=$H '{printf "%d %d", $1*w, $2*h}'); return; }; sleep 0.6; done; echo "MISSING $1" >&2; }
tap() { p=$(where "$1"); [ -n "$p" ] && ./pointer click $p; sleep ${2:-1.5}; }
shot() { sleep 0.5; xcrun simctl io "$id" screenshot "out/$kind-$1.png" >/dev/null 2>&1; echo "SAY $1: $(./ocr "out/$kind-$1.png" | cut -d'(' -f1 | grep -iE "zz|saved url|http|search" | tr '\n' '|')"; }
menu() { ./pointer press $1 1100; sleep 2; tap "Edit Tab"; tap "$2" 2; }
./pointer windows | grep -v " 0 0 " | head -8; screencapture -x "out/$kind-screen.png"; shot a-start
row=$(where "Apple sideb"); echo "row $row"; menu "$row" "Edit URL"; shot b-row; keys 'keystroke "zz"'; shot c-row-typed; keys 'key code 53'; ./pointer click $(pt $((W/2)) $((H-140))); sleep 1.5
menu "$pin" "Change Icon"; shot d-icon; tap "Search"; keys 'keystroke "zz"'; shot e-icon-typed; ./pointer click $(pt $((W/2)) $((H-140))); sleep 1.5
./pointer click $pin; sleep 6; shot f-page; menu "$pin" "Edit URL"; shot g-page-field; keys 'keystroke "zz"'; shot h-page-typed
