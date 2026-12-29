set -uo pipefail
here="$PWD/.space-check"; cd "$RUNNER_TEMP"; ditto -x -k MenuCheck.zip products
runtime=$(xcrun simctl list runtimes -j | python3 -c 'import json,sys; r=[x for x in json.load(sys.stdin)["runtimes"] if x["isAvailable"] and x["platform"]=="iOS"]; print(sorted(r,key=lambda x:[int(p) for p in x["version"].split(".")])[-1]["identifier"])')
run=$(find products -name "*.xctestrun" | head -1)
dev=$(xcrun simctl create "$1" "$2" "$runtime") || exit 0; xcrun simctl boot "$dev"; xcrun simctl bootstatus "$dev" >/dev/null
while read -r name steps; do [ -z "$name" ] && continue
  out="/tmp/menu/$1-$name"; mkdir -p "$out"
  ( n=0; while [ $n -lt 220 ]; do xcrun simctl io "$dev" screenshot --type=jpeg "$out/frame-$(printf %03d $n).jpg" >/dev/null 2>&1; n=$((n+1)); done ) & frames=$!
  TEST_RUNNER_OUT="$out" TEST_RUNNER_STEPS="$steps" xcodebuild test-without-building -xctestrun "$run" -destination "id=$dev" < /dev/null > "$out/x.log" 2>&1 || { echo "FAILED"; grep -E "rror:" "$out/x.log" | head -8; }
  kill $frames; echo "=== $1 $name"; cat "$out/log.txt"
  for f in "$out"/*.png; do [ -f "$f" ] || continue; sips -Z 1300 -s format jpeg -s formatOptions 65 "$f" --out "${f%.png}.jpg" >/dev/null; echo "SHOT ios-$1-$name-$(basename "${f%.png}") $(base64 -i "${f%.png}.jpg" | tr -d '\n')"; done
  last=""; sent=0; for f in "$out"/frame-*.jpg; do
    if [ "$1" = iphone ]; then sips -c 200 1206 --cropOffset 180 0 "$f" --out s.jpg >/dev/null 2>&1; else sips -c 150 520 --cropOffset 245 0 "$f" --out s.jpg >/dev/null 2>&1; fi
    sips -Z 520 -s format jpeg -s formatOptions 60 s.jpg --out s.jpg >/dev/null 2>&1; h=$(md5 -q s.jpg); [ "$h" = "$last" ] && continue; last=$h; sent=$((sent+1)); [ $sent -gt 45 ] && break
    echo "SHOT ios-$1-$name-$(basename "${f%.jpg}") $(base64 -i s.jpg | tr -d '\n')"; done
  for f in "$out"/*.txt; do [ "$f" = "$out/log.txt" ] || { echo "DUMP $(basename "$f")"; grep -E "Space|space|Work|Personal|Button" "$f" | cut -c1-170 | head -60; }; done
done < "$here/steps-$1.txt"
exit 0
