[ -n "${server:-}" ] || { python3 "$here/server.py" >> web.log 2>&1 & server=$!; sleep 2; }
if [ $kind = iPhone ]; then pt() { echo $((759+$1)) $((138+$2)); }; else pt() { python3 -c "print(815+$1*.7627, 151+$2*.7627)"; }; fi
film() { xcrun simctl io "$id" recordVideo --codec h264 --force "out/$kind-$1.mp4" & filming=$!; sleep 2; }
cut_() { sleep 1; kill -INT $filming; wait $filming; }
at() { ./ax "$sim" find "$1" | head -1; }
see() { echo "STATE $VERSION $kind $1"; grep ASK web.log | sort | uniq -c; ./ax "$sim" state | grep -iE "note|reading|Background|open|SELECTED" | head -14; xcrun simctl io "$id" screenshot "out/$kind-$1.png" >/dev/null 2>&1; }
[ $kind = iPhone ] && mid="200 380" || mid="700 500"
hold() { ./pointer press $(pt $mid) 1300; sleep 4; }
: > web.log
xcrun simctl openurl "$id" 'crest://open?url=http%3A%2F%2F127.0.0.1%3A8810%2Fbig'; sleep 10
for i in 1 2 3 4; do ./ax "$sim" state >/dev/null; sleep 4; click Open && break; done; for i in $(seq 40); do grep -q big web.log && break; sleep 1; done; sleep 6; see 1-quick
click peek-open-selected-space; sleep 4; see 2-reading
echo "--- hold the link, then hold Open In"; film grow; hold; cut_; see 3-peek; ./ax "$sim" dump | grep -i "peek-" | cut -c1-150; b=$(at peek-open-selected-space); echo "button $b"
film held; (./pointer press $b 1800) & sleep 1.3; xcrun simctl io "$id" screenshot "out/$kind-4-held.png" >/dev/null 2>&1; wait $!; sleep 4; cut_; see 5-kept-behind
echo "--- the menu's row"; hold; click peek-link-menu-control; see 6-menu; film menu; click "Open in Background"; sleep 3; cut_; see 7-kept-from-menu
echo "--- slide off"; hold; ./pointer pressoff $(at peek-open-selected-space); sleep 3; see 8-slid-off
echo "--- plain tap"; click peek-open-selected-space; sleep 3; see 9-plain
echo "--- the tabs"; click tab-viewer-button || ./ax "$sim" dump | grep -iE "tab" | cut -c1-140 | head; sleep 2; see 10-tabs
