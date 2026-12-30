set -uo pipefail
here="$PWD/.tab-pages"; cd "$RUNNER_TEMP"; for v in before after; do ditto -x -k $v/MenuCheck.zip products-$v; done
xcrun simctl list runtimes | tail -4
runtime=$(xcrun simctl list runtimes -j | python3 -c 'import json,sys; r=[x for x in json.load(sys.stdin)["runtimes"] if x["isAvailable"] and x["platform"]=="iOS"]; print(sorted(r,key=lambda x:[int(p) for p in x["version"].split(".")])[-1]["identifier"])')
mkdir -p /tmp/menu; : > /tmp/menu/web.log; python3 "$here/server.py" /tmp/menu/web.log & sleep 1
check() {
  dev=$(xcrun simctl create "$1" "$2" "$runtime"); xcrun simctl boot "$dev"; xcrun simctl bootstatus "$dev" >/dev/null
  while read -r name steps; do [ -z "$name" ] && continue; run=$(find "products-${name%%-*}" -name "*.xctestrun" | head -1)
    nl=$'\n'; steps="${steps//@@/$nl}"; out="/tmp/menu/$1-$name"; mkdir -p "$out"
    TEST_RUNNER_OUT="$out" TEST_RUNNER_STEPS="$steps" xcodebuild test-without-building -xctestrun "$run" -destination "id=$dev" < /dev/null > "$out/x.log" 2>&1 || { echo "FAILED"; grep -E "error|rror:" "$out/x.log" | head -8; }
    data=$(xcrun simctl get_app_container "$dev" "$(xcrun simctl listapps "$dev" | grep -oE "com\.pauldavis\.crest[A-Za-z.]*" | grep -vi -E "check|test|group" | sort -u | head -1)" data); echo "FILES $name $data"; find "$data" -name "*.webarchive-state" | wc -l; find "$data" -type f -ipath "*histor*" | wc -l
    echo "=== $VERSION $1 $name"; cat "$out/log.txt"
    for f in "$out"/*.png; do [ -f "$f" ] || continue; sips -Z 1100 -s format jpeg -s formatOptions 60 "$f" --out "${f%.png}.jpg" >/dev/null; echo "SHOT $VERSION-$1-$name-$(basename "${f%.png}") $(base64 -i "${f%.png}.jpg" | tr -d '\n')"; done
    for f in "$out"/*.txt; do [ "$f" = "$out/log.txt" ] || { echo "STATE $VERSION $1 $name $(basename "$f" .txt)"; python3 "$here/state.py" "$f"; }; done
  done < "$here/steps-upgrade-ios.txt"
  xcrun simctl shutdown "$dev"
}
check iphone "iPhone 17 Pro"; exit 0
