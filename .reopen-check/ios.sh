set -uo pipefail
here="$PWD/.reopen-check"; cd "$RUNNER_TEMP"; sw_vers; xcodebuild -version; ditto -x -k CrestMobile.zip apps; app="$PWD/apps/CrestMobile.app"
bundle=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Info.plist"); echo "$bundle"
: > web.log; python3 "$here/server.py" web.log & sleep 1
xcrun simctl list runtimes; xcrun simctl list devicetypes | grep -E "iPhone 17|iPad Pro 11" | head
runtime=$(xcrun simctl list runtimes -j | python3 -c 'import json,sys; r=[x for x in json.load(sys.stdin)["runtimes"] if x["isAvailable"] and x["platform"]=="iOS"]; print(sorted(r,key=lambda x:[int(p) for p in x["version"].split(".")])[-1]["identifier"])')
shot() { xcrun simctl io "$dev" screenshot "$1.png" >/dev/null 2>&1; sips -Z 1000 -s format jpeg -s formatOptions 55 "$1.png" --out "$1.jpg" >/dev/null; echo "SHOT $1 $(base64 -i "$1.jpg" | tr -d '\n')"; }
link() { xcrun simctl openurl "$dev" "crest://open?url=http%3A%2F%2F127.0.0.1%3A8123%2F$1"; }
launch() { : > web.log; date +%H:%M:%S; SIMCTL_CHILD_CREST_ISOLATED_SESSION=1 SIMCTL_CHILD_CREST_ISOLATED_PERSISTENCE_ID=reopen SIMCTL_CHILD_CREST_USE_IN_MEMORY_CREDENTIALS=1 xcrun simctl launch "$dev" "$bundle"; }
rows() { data=$(xcrun simctl get_app_container "$dev" "$bundle" data); f=$(find "$data" -name device.sqlite -path "*Isolated*" -not -path "*recovery*" | head -1); echo "$f"; sqlite3 "$f" "select count(*) from device_loaded_tab; select reopening_pages from device_launch"; }
check() {
  dev=$(xcrun simctl create "$1" "$2" "$runtime"); xcrun simctl boot "$dev"; xcrun simctl bootstatus "$dev" >/dev/null; xcrun simctl install "$dev" "$app"
  xcrun simctl spawn "$dev" defaults write com.apple.launchservices.schemeapproval 'com.apple.CoreSimulator.CoreSimulatorBridge-->crest' "$bundle"
  echo "== $1: open three links"
  launch; sleep 12; xcrun simctl terminate "$dev" "$bundle"; sleep 1; rows
  sqlite3 "$f" "INSERT INTO device_link VALUES(0,'mostRecentSpace',NULL,'x','x') ON CONFLICT(id) DO UPDATE SET destination='mostRecentSpace'; delete from device_launch"
  launch; sleep 10; shot "$1-first"
  for n in first second third; do link "$1-$n"; sleep 6; [ $n = first ] && shot "$1-link"; done; cat web.log; shot "$1-loaded"; rows
  echo "== $1: the system ends it in the background, then it opens again"
  xcrun simctl launch "$dev" com.apple.Preferences >/dev/null; sleep 5; xcrun simctl terminate "$dev" "$bundle"; sleep 1; rows; launch; sleep 5; shot "$1-again-early"; sleep 17; cat web.log; shot "$1-again"; rows
  echo "== $1: it ends while reopening, then it opens again"
  xcrun simctl terminate "$dev" "$bundle"; sleep 1; launch; sleep 15; cat web.log; shot "$1-afterend"; rows
  xcrun simctl shutdown "$dev"
}
check iphone "iPhone 17 Pro"
check ipad "iPad Pro 11-inch (M5)"
cd "$GITHUB_WORKSPACE"; f=$(xcrun --find swift-format); "$f" lint --strict --configuration .swift-format $(cat "$here/swift-files") && echo "swift-format clean"
