#!/bin/bash
# measure.sh ios|mac <app>
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"; app="$2"; cd "$RUNNER_TEMP"; bundle=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/$([ "$1" = mac ] && echo Contents/)Info.plist")
cc -O2 -o watch "$here/watch.c"; python3 "$here/lists.py" "$PWD/lists"; sysctl -n hw.memsize
visit() { :; }; shot() { :; } # the Mac asks for the rules with its first page
one() { # start, stop and data come from the caller
  local name="$1" root folder pid round
  pid=$(start); echo "$name first launch pid $pid"; visit "$pid"; shot first; sleep 20; stop "$pid"; sleep 2; root=$(data)
  folder=$(find "$root" -maxdepth 9 -type d -name ContentFilter 2>/dev/null | head -1); echo "folder ${folder#$root}"; [ -n "$folder" ] || { find "$root" -maxdepth 5 | head -40; return; }
  for round in 1 2 3; do
    python3 "$here/seed.py" "$folder" "$PWD/lists"
    pid=$(start); echo "== $name converting, round $round"; ./watch "$pid" "$folder" 45 & sleep 0.2; visit "$pid"; wait; stop "$pid"; sleep 2
    [ $round = 1 ] && python3 "$here/rules.py" "$folder"
  done
  pid=$(start); echo "== $name nothing to convert"; ./watch "$pid" "$folder" 20 & sleep 0.2; visit "$pid"; wait; stop "$pid"; sleep 1
  echo "crash reports: $(ls ~/Library/Logs/DiagnosticReports 2>/dev/null | grep -ci crest)"
}
if [ "$1" = ios ]; then
  runtime=$(xcrun simctl list runtimes -j | python3 -c 'import json,sys; r=[x for x in json.load(sys.stdin)["runtimes"] if x["isAvailable"] and x["platform"]=="iOS" and {"iPhone 17 Pro","iPad Pro 11-inch (M5)"} <= {d["name"] for d in x["supportedDeviceTypes"]}]; print(sorted(r,key=lambda x:[int(p) for p in x["version"].split(".")])[-1]["identifier"])')
  echo "$runtime"
  for model in "iPhone 17 Pro" "iPad Pro 11-inch (M5)"; do
    dev=$(xcrun simctl create probe "$model" "$runtime"); xcrun simctl boot "$dev"; perl -e 'alarm 300; exec @ARGV' xcrun simctl bootstatus "$dev" > /dev/null; xcrun simctl install "$dev" "$app"
    start() { xcrun simctl launch "$dev" "$bundle" -crest.onboarding.completed YES | awk '{print $NF}'; }
    stop() { xcrun simctl terminate "$dev" "$bundle"; }
    data() { xcrun simctl get_app_container "$dev" "$bundle" data; }
    one "$model"; xcrun simctl shutdown "$dev"
  done
else
  xattr -cr "$app"; bin="$app/Contents/MacOS/$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$app/Contents/Info.plist")"
  defaults write com.pauldavis.crest.isolated.memory crest.onboarding.completed -bool YES
  start() { open -n --env CREST_ISOLATED_SESSION=1 --env CREST_ISOLATED_PERSISTENCE_ID=memory --env CREST_USE_IN_MEMORY_CREDENTIALS=1 "$app" --args -ApplePersistenceIgnoreState YES; for _ in $(seq 100); do p=$(pgrep -f "$bin" | head -1); [ -n "$p" ] && break; sleep 0.05; done; sleep 14; echo "$p"; }
  osa() { osascript -e 'tell application "System Events" to tell (first process whose unix id is '"$1"')' -e 'set frontmost to true' -e "$2" -e 'end tell' 2>&1 | grep -i error; }
  visit() { osa "$1" 'keystroke "t" using command down'; sleep 1; osa "$1" 'keystroke "example.com"'; osa "$1" 'key code 36'; }
  shot() { sleep 4; screencapture -x "$1.png"; sips -Z 1000 -s format jpeg -s formatOptions 50 "$1.png" --out "$1.jpg" > /dev/null; echo "SHOT $1 $(base64 -i "$1.jpg" | tr -d '\n')"; }
  stop() { kill "$1"; sleep 2; }
  data() { echo "$HOME/Library/Application Support"; }
  one Mac
fi
echo "PART DONE"
