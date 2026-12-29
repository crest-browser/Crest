set -uo pipefail
here="$PWD/.copy-check"; cd "$RUNNER_TEMP"; ditto -x -k CopyCheck.zip products
run=$(find "$PWD/products" -name "*.xctestrun" | head -1); app=$(find "$PWD/products" -maxdepth 4 -name "*.app" | grep -v Runner | head -1); bundle=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Info.plist")
dev=$(bash "$here/device.sh"); xcrun simctl boot "$dev"; xcrun simctl bootstatus "$dev" >/dev/null; xcrun simctl install "$dev" "$app"
go() { env ${1:+SIMCTL_CHILD_DOTNET_GCHeapHardLimit=$1} SIMCTL_CHILD_CREST_ISOLATED_SESSION=1 SIMCTL_CHILD_CREST_ISOLATED_PERSISTENCE_ID=copy SIMCTL_CHILD_CREST_USE_IN_MEMORY_CREDENTIALS=1 xcrun simctl launch "$dev" "$bundle" -crest.onboarding.completed YES | awk '{print $NF}'; }
go "" ; root=~/Library/Developer/CoreSimulator/Devices/$dev/data; library=""
for i in $(seq 40); do library=$(find "$root/Containers" -name spaces.sqlite -path "*Library/spaces.sqlite" 2>/dev/null | head -1); [ -n "$library" ] && break; sleep 2; done; sleep 12; xcrun simctl terminate "$dev" "$bundle"; sleep 1; data="$root/Containers"
[ -n "$library" ] || { echo "no library found"; find "$root/Containers" -name "*.sqlite*" | head; ls ~/Library/Logs/DiagnosticReports | head; xcrun simctl io "$dev" screenshot s.png; sips -Z 700 -s format jpeg s.png --out s.jpg >/dev/null; echo "SHOT $VERSION-none $(base64 -i s.jpg | tr -d '\n')"; exit 1; }
home=$(dirname "$(dirname "$library")"); echo "home ${home#"$data"}"; ls "$home"
fresh() { xcrun simctl terminate "$dev" "$bundle" 2>/dev/null; rm -rf "${home:?}/Library"; rm -f "${home:?}"/session.sqlite*; cp -a made/Library made/session.sqlite "${home:?}/"; python3 "$here/stamp.py" "$home"; }
stack() { for i in $(seq ${1:-15}); do f=$(ls -t ~/Library/Logs/DiagnosticReports/Crest*.ips 2>/dev/null | head -1); [ -n "$f" ] && break; sleep 1; done; [ -n "$f" ] || { echo "no crash report"; return; }; python3 -c '
import json,sys; t=open(sys.argv[1]).read().split("\n",1)[1]; d=json.loads(t); th=d["threads"][d["faultingThread"]]; print("CRASH", th.get("name"), "|".join((f.get("symbol") or "?")[-60:] for f in th["frames"][:24]))' "$f"; mv "$f" "$RUNNER_TEMP/"; }
owed() { sqlite3 "$home/Library/spaces.sqlite" "select json_extract(cast(data as text),'\$.owed') from library_entry where kind='older_copy'"; }
echo "== launches with capped memory"
for mb in ${CAPS:-500 540 580 640 700}; do fresh; for n in 1 2; do pid=$(go "$(printf 0x%x $((mb<<20)))"); s=$(date +%s)
  for i in $(seq 25); do kill -0 "$pid" 2>/dev/null || break; sleep 1; done
  if kill -0 "$pid" 2>/dev/null; then echo "cap $mb launch $n: open after 25 s, copy owed $(owed), started $([ -f "$home/session.sqlite.cloud-recovery" ] && echo yes || echo no)"; else echo "cap $mb launch $n: ENDED after $(($(date +%s)-s)) s, copy owed $(owed)"; sleep 3; stack; fi; xcrun simctl terminate "$dev" "$bundle" 2>/dev/null; sleep 1; done; done
flow() { fresh; o="$PWD/out-$1"; mkdir -p "$o"; ( while :; do t=$(stat -f %Fm "$home/session.sqlite.cloud-recovery" 2>/dev/null) && { echo "$t COPY STARTS" > "$o/copy.txt"; exit; }; sleep 0.1; done ) & w=$!
  TEST_RUNNER_OUT="$o" TEST_RUNNER_CAP="$3" TEST_RUNNER_STEPS="$2" xcodebuild test-without-building -xctestrun "$run" -destination "id=$dev" < /dev/null > "$o/x.log" 2>&1 || grep -E "rror:" "$o/x.log" | head -5
  kill $w 2>/dev/null; echo "== $1"; cat "$o/log.txt" "$o/copy.txt" 2>/dev/null | sort -n; echo "owed $(owed)"; stack 4
  for f in "$o"/*.png; do [ -f "$f" ] && sips -Z 900 -s format jpeg -s formatOptions 55 "$f" --out "${f%.png}.jpg" >/dev/null && echo "SHOT $VERSION-$1-$(basename "${f%.png}") $(base64 -i "${f%.png}.jpg" | tr -d '\n')"; done; }
flow quiet "launch;keyboard;wait=20;shot=end" "${UICAP:-}"
flow tabs "launch;keyboard;dismiss;tabs;wait=0.5;shot=tabs;wait=12;shot=end" "${UICAP:-}"
flow search "launch;keyboard;type=example.com;wait=8;tabs;wait=1;shot=tabs;wait=8;shot=end" "${UICAP:-}"
echo DONE; exit 0
