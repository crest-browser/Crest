[ -n "${server:-}" ] || { python3 "$here/server.py" >> web.log 2>&1 & server=$!; sleep 2; swiftc -O -o ocr "$here/ocr.swift"; }
if [ $kind = iPhone ]; then W=402; H=874; pt() { echo $((759+$1)) $((138+$2)); }; mid="200 380"; more="352 735"; tabs="368 809"
else W=820; H=1180; pt() { python3 -c "print(815+$1*.7627, 151+$2*.7627)"; }; mid="520 560"; more="760 1007"; tabs=""; fi
film() { xcrun simctl io "$id" recordVideo --codec h264 --force "out/$kind-$1.mp4" 2>/dev/null & filming=$!; sleep 2; }
cut_() { sleep 1; kill -INT $filming; wait $filming; }
see() { echo "STATE $VERSION $kind $1"; tr -d "\000" < web.log | grep ASK | sort | uniq -c; xcrun simctl io "$id" screenshot "out/$kind-$1.png" >/dev/null 2>&1; ./ocr "out/$kind-$1.png" | cut -d'(' -f1 | tr '\n' '/'; echo; }
word() { xcrun simctl io "$id" screenshot now.png >/dev/null 2>&1; f=$(./ocr now.png "$1"); [ -n "$f" ] || { echo "MISSING $1" >&2; return 1; }; pt $(echo $f | awk -v w=$W -v h=$H '{printf "%d %d", $1*w, $2*h}'); }
hold() { ./pointer press $(pt $mid) 1300; sleep 4; }
: > web.log
xcrun simctl openurl "$id" 'crest://open?url=http%3A%2F%2F127.0.0.1%3A8810%2Fbig'; sleep 10
for i in 1 2 3 4; do ./ax "$sim" state >/dev/null; sleep 4; click Open && break; done; for i in $(seq 40); do grep -q big web.log && break; sleep 1; done; sleep 6; see 1-quick
./pointer click $(word "Open In"); sleep 5; see 2-reading
echo "--- hold the link, then hold Open In"; film grow; hold; cut_; see 3-peek; b=$(word "Open In"); echo "button $b"
film held; (./pointer press $b 2600) & sleep 1.2; xcrun simctl io "$id" screenshot "out/$kind-4-held.png" >/dev/null 2>&1; wait $!; sleep 4; cut_; see 5-kept-behind
echo "--- the menu's row"; hold; ./pointer click $(pt $more); sleep 3; see 6-menu; b=$(word "Open in Background"); echo "row $b"; film menu; [ -n "$b" ] && ./pointer click $b; sleep 3; cut_; see 7-kept-from-menu
echo "--- slide off"; hold; b=$(word "Open In"); ./pointer pressoff $b; sleep 3; see 8-slid-off
echo "--- plain tap"; ./pointer click $(word "Open In"); sleep 4; see 9-plain
[ -n "$tabs" ] && { ./pointer click $(pt $tabs); sleep 3; }; see 10-tabs
