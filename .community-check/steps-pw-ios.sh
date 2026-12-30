# The password popup on a site that allows only a hyphen, opened by a link from another app.
[ -n "${server:-}" ] || { python3 "$here/server.py" >> web.log 2>&1 & server=$!; sleep 2; }
if [ $kind = iPhone ]; then tap() { ./pointer click $((759+$1)) $((138+$2)); sleep ${3:-3}; }; mid="200 400"
else tap() { ./pointer click $(python3 -c "print(815+$1*.7627, 151+$2*.7627)"); sleep ${3:-3}; }; mid="512 500"; fi
see() { echo "STATE $VERSION $kind $1"; ./ax "$sim" state | grep -iE "strong|random|symbol|characters|only|-" | head -12; xcrun simctl io "$id" screenshot "out/$kind-$1.png" >/dev/null 2>&1; }
: > web.log
xcrun simctl openurl "$id" 'crest://open?url=http%3A%2F%2F127.0.0.1%3A8810%2Fpw1'; sleep 10
for i in 1 2 3 4; do ./ax "$sim" state >/dev/null; sleep 4; click Open && break; done; sleep 12; see 1-page
tap $mid 5; see 2-popup
for n in 1 2 3; do click "Another Password" 2; see 3-another-$n; done
./ax "$sim" dump | grep -iE "random|strong" | head; at=$(./ax "$sim" find "Random with Symbols" | head -1); [ -n "$at" ] || at=$(./ax "$sim" dump | grep "Random with Symbols" | head -1 | grep -oE "\([0-9., ]+\)$" | tr -d '(),' | awk '{print $1+$3/2, $2+$4/2}'); echo "row at $at"; [ -n "$at" ] && ./pointer click $at; sleep 4; see 4-filled
sed "s/^SAY/SAY $kind/" web.log | grep "pw1"
