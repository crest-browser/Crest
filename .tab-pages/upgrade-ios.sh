set -uo pipefail
here="$PWD/.tab-pages"; cd "$RUNNER_TEMP"; for v in before after; do ditto -x -k $v/MenuCheck.zip products-$v; done
runtime=$(xcrun simctl list runtimes -j | python3 -c 'import json,sys; r=[x for x in json.load(sys.stdin)["runtimes"] if x["isAvailable"] and x["platform"]=="iOS"]; print(sorted(r,key=lambda x:[int(p) for p in x["version"].split(".")])[-1]["identifier"])')
run=$(find products-after -name "*.xctestrun" | head -1)
app() { find "$RUNNER_TEMP/products-$1" -maxdepth 4 -name "*.app" | grep -v Runner | head -1; }
bundle=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$(app after)/Info.plist")
mkdir -p /tmp/menu; : > /tmp/menu/web.log; python3 "$here/server.py" /tmp/menu/web.log & sleep 1
check() {
  dev=$(xcrun simctl create "$1" "$2" "$runtime"); xcrun simctl boot "$dev"; xcrun simctl bootstatus "$dev" >/dev/null
  answers() { while :; do [ -f /tmp/menu/ask ] && { what=$(cat /tmp/menu/ask); rm /tmp/menu/ask; sleep 1; xcrun simctl terminate "$dev" "$bundle"
    [ "$what" = before ] && xcrun simctl uninstall "$dev" "$bundle"
    [ "$what" = again ] || xcrun simctl install "$dev" "$(app "$what")"
    data=$(xcrun simctl get_app_container "$dev" "$bundle" data)
    count() { echo "$1: old files $(find "$data" -name '*.webarchive-state' | wc -l), core files $(find "$data" -type f -path '*TabHistory/*' | wc -l)"; }
    { count "$what, before it starts"; xcrun simctl launch "$dev" "$bundle" -crest.onboarding.completed YES; sleep 9; count "$what, running"; } > /tmp/menu/part 2>&1; mv /tmp/menu/part /tmp/menu/answer; }; sleep 1; done; }
  answers & watcher=$!
  steps=$(cat "$here/steps-upgrade-ios.txt"); nl=$'\n'; steps="${steps//@@/$nl}"; out="/tmp/menu/$1"; mkdir -p "$out"
  TEST_RUNNER_OUT="$out" TEST_RUNNER_STEPS="$steps" xcodebuild test-without-building -xctestrun "$run" -destination "id=$dev" < /dev/null > "$out/x.log" 2>&1 || { echo "FAILED"; grep -E "error|rror:" "$out/x.log" | head -8; }
  echo "=== upgrade $1"; cat "$out/log.txt"
  for f in "$out"/*.png; do [ -f "$f" ] || continue; sips -Z 1100 -s format jpeg -s formatOptions 60 "$f" --out "${f%.png}.jpg" >/dev/null; echo "SHOT upgrade-$1-$(basename "${f%.png}") $(base64 -i "${f%.png}.jpg" | tr -d '\n')"; done
  kill $watcher; xcrun simctl shutdown "$dev"
}
check iphone "iPhone 17 Pro"; check ipad "iPad Pro 11-inch (M5)"; exit 0
