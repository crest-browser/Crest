[ -n "${server:-}" ] || { python3 "$here/server.py" >> web.log 2>&1 & server=$!; sleep 2; }
if [ $kind = iPhone ]; then pt() { echo $((759+$1)) $((138+$2)); }; mid="200 380"; open_="190 806"; more="364 806"; tabs="364 806"
else pt() { python3 -c "print(815+$1*.7627, 151+$2*.7627)"; }; mid="520 560"; open_="600 1007"; more="760 1007"; tabs=""; fi
film() { xcrun simctl io "$id" recordVideo --codec h264 --force "out/$kind-$1.mp4" 2>/dev/null & filming=$!; sleep 2; }
cut_() { sleep 1; kill -INT $filming; wait $filming; }
see() { echo "STATE $VERSION $kind $1"; tr -d "\000" < web.log | grep ASK | sort | uniq -c; ./ax "$sim" state | grep -iE "note|reading|Background|Button .*open|SELECTED" | head -14; xcrun simctl io "$id" screenshot "out/$kind-$1.png" >/dev/null 2>&1; }
hold() { ./pointer press $(pt $mid) 1300; sleep 4; }
: > web.log
xcrun simctl openurl "$id" 'crest://open?url=http%3A%2F%2F127.0.0.1%3A8810%2Fbig'; sleep 10
for i in 1 2 3 4; do ./ax "$sim" state >/dev/null; sleep 4; click Open && break; done; for i in $(seq 40); do grep -q big web.log && break; sleep 1; done; sleep 6; see 1-quick
./pointer click $(pt $open_); sleep 5; see 2-reading
echo "--- hold the link, then hold Open In"; film grow; hold; cut_; see 3-peek; ./ax "$sim" dump | cut -c1-130 | tail -40
film held; (./pointer press $(pt $open_) 2200) & sleep 1.2; xcrun simctl io "$id" screenshot "out/$kind-4-held.png" >/dev/null 2>&1; wait $!; sleep 4; cut_; see 5-kept-behind
echo "--- the menu's row"; hold; ./pointer click $(pt $more); sleep 3; see 6-menu; ./ax "$sim" dump | grep -i "background" | cut -c1-140; film menu; click "Open in Background"; sleep 3; cut_; see 7-kept-from-menu
echo "--- slide off"; hold; ./pointer pressoff $(pt $open_); sleep 3; see 8-slid-off
echo "--- plain tap"; ./pointer click $(pt $open_); sleep 4; see 9-plain
[ -n "$tabs" ] && { ./pointer click $(pt $tabs); sleep 3; }; see 10-tabs
