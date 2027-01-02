set -uo pipefail
here="$PWD/.menu-check"; cd "$RUNNER_TEMP"; ditto -x -k MenuCheck.zip products; mkdir -p /tmp/menu
runtime=$(xcrun simctl list runtimes -j | python3 -c 'import json,sys; r=[x for x in json.load(sys.stdin)["runtimes"] if x["isAvailable"] and x["platform"]=="iOS"]; print(sorted(r,key=lambda x:[int(p) for p in x["version"].split(".")])[-1]["identifier"])')
echo "$runtime"; xcrun simctl list devicetypes | grep -iE "iphone (1[78]|2|air|duo|fold)|duo|fold|mini"
run=$(find products -name "*.xctestrun" | head -1)
python3 "$here/site.py" & site=$!
# Films while /tmp/menu/film names a film, with the Simulator's slow animations on.
film() {
  local now="" want pid="" n=0
  while :; do
    want=$(cat /tmp/menu/film 2>/dev/null || true)
    if [ "$want" != "$now" ]; then
      if [ -n "$pid" ]; then kill -INT "$pid"; wait "$pid"; pid=""; slow 0; fi
      [ -n "$want" ] && { slow 1; xcrun simctl io "$1" recordVideo $([ "$KIND" = duo ] && echo --display=1) --codec h264 --force "$2/$want.mov" >"$2/film.err" 2>&1 & pid=$!; }
      now="$want"
    fi
    if [ "$KIND" = duo ] && [ -n "$now" ]; then n=$((n + 1)); xcrun simctl io "$1" screenshot --display=1 --type jpeg "$2/$now-$(printf %03d $n).jpeg" >/dev/null 2>&1; else sleep 0.1; fi
  done
}
slow() { xcrun simctl spawn "$dev" notifyutil -s com.apple.UIKit.SimulatorSlowMotionAnimationState "$1" -p com.apple.UIKit.SimulatorSlowMotionAnimationState >/dev/null; }
check() {
  [ -f "$here/steps-$1.txt" ] || return
  dev=$(xcrun simctl create "$1" "$2" "$runtime") || return; xcrun simctl boot "$dev"; xcrun simctl bootstatus "$dev" >/dev/null
  while read -r name steps; do [ -z "$name" ] && continue
    nl=$'\n'; steps="${steps//@@/$nl}"; out="/tmp/menu/$1-$name"; mkdir -p "$out"; rm -f /tmp/menu/film
    film "$dev" "$out" & filming=$!
    TEST_RUNNER_OUT="$out" TEST_RUNNER_STEPS="$steps" xcodebuild test-without-building -xctestrun "$run" -destination "id=$dev" < /dev/null > "$out/x.log" 2>&1 || { echo "FAILED"; grep -E "error|rror:" "$out/x.log" | head -8; }
    sleep 2; kill $filming
    echo "=== $VERSION $1 $name"; cat "$out/log.txt" "$out/film.err"
    for f in "$out"/*.jpeg; do [ -f "$f" ] || continue; sips -Z 1000 "$f" >/dev/null; echo "SHOT $VERSION-$1-$name-$(basename "$f") $(base64 -i "$f" | tr -d '\n')"; done
    for f in "$out"/*.png; do [ -f "$f" ] || continue; sips -Z 900 -s format jpeg -s formatOptions 60 "$f" --out "${f%.png}.jpg" >/dev/null; echo "SHOT $VERSION-$1-$name-$(basename "${f%.png}").jpg $(base64 -i "${f%.png}.jpg" | tr -d '\n')"; done
    for f in "$out"/*.mov; do [ -f "$f" ] || continue; ls -l "$f"; base64 -i "$f" | tr -d '\n' | fold -w 50000 | while read -r line || [ -n "$line" ]; do echo "SHOT $VERSION-$1-$name-$(basename "$f") $line"; done; done
  done < "$here/steps-$1.txt"
  xcrun simctl shutdown "$dev"
}
pick() { xcrun simctl list runtimes -j | python3 -c 'import json,sys; r=[x for x in json.load(sys.stdin)["runtimes"] if x["isAvailable"] and x["platform"]=="iOS" and any(d["name"]==sys.argv[1] for d in x["supportedDeviceTypes"])]; print(sorted(r,key=lambda x:[int(p) for p in x["version"].split(".")])[-1]["identifier"])' "$1"; }
case "$KIND" in
  iphone) check iphone "iPhone 17 Pro" ;;
  pages|again) check "$KIND" "iPhone 17 Pro" ;;
  old) xcrun simctl list runtimes; runtime=$(xcrun simctl list runtimes -j | python3 -c 'import json,sys; r=[x["identifier"] for x in json.load(sys.stdin)["runtimes"] if x["isAvailable"] and x["platform"]=="iOS" and x["version"].startswith("26.")]; print(r[0] if r else "")'); echo "old $runtime"; check old "iPhone 17 Pro" ;;
  duo) runtime=$(pick "iPhone Duo"); echo "duo $runtime"; check duo "iPhone Duo" ;;
esac
tail -5 /tmp/menu/*/x.log | cut -c1-300
kill $site; exit 0
