# Opens made-up libraries in the built app and films each launch.
set -uo pipefail
here="$PWD"; fx="$here/CrestCore/tests/CrestCore.Tests/Session/Fixtures/maximal-session.json"; cd "$RUNNER_TEMP"; ditto -x -k app.zip app; app=$(ls -d app/*.app | head -1)
info="$PWD/$app/Info"; [ "$KIND" = mac ] && info="$PWD/$app/Contents/Info"; id=$(defaults read "$info" CFBundleIdentifier); echo "$app $id"
emit() { base64 -i "$1" | tr -d '\n' | fold -w 50000 | while read -r line || [ -n "$line" ]; do echo "SHOT $VERSION-$KIND-$(basename "$1") $line"; done; }
space() { printf %s "$1" | shasum -a 256 | cut -d' ' -f1; }
for size in 2 10 24; do python3 "$here/.library-look/make.py" "$fx" "$PWD/lib-$size.sqlite" $size; done; ls -l lib-*
if [ "$KIND" = mac ]; then
  root="$HOME/Library/Application Support/Crest/ControlPlane/Isolated"; bin="$PWD/$app/Contents/MacOS/$(defaults read "$info" CFBundleExecutable)"
else
  runtime=$(xcrun simctl list runtimes -j | python3 -c 'import json,sys; r=[x for x in json.load(sys.stdin)["runtimes"] if x["isAvailable"] and x["platform"]=="iOS"]; print(sorted(r,key=lambda x:[int(p) for p in x["version"].split(".")])[-1]["identifier"])')
  type="iPhone 17 Pro"; [ "$KIND" = ipad ] && type="iPad Pro 11-inch (M5)"
  dev=$(xcrun simctl create look "$type" "$runtime"); xcrun simctl boot "$dev"; xcrun simctl bootstatus "$dev" >/dev/null; xcrun simctl install "$dev" "$app"
  root="$(xcrun simctl get_app_container "$dev" "$id" data)/Library/Application Support/Crest/ControlPlane/Isolated"
fi
for size in 2 10 24; do
  name="look$size"; dir="$root/$(space "$name")"; mkdir -p "$dir"; cp "lib-$size.sqlite" "$dir/session.sqlite"
  for n in 1 2 3; do
    film="$PWD/$size-$n.mov"
    if [ "$KIND" = mac ]; then
      for i in $(seq 1 24); do sleep 0.3; screencapture -x -t jpg "$PWD/$size-$n-$(printf %02d $i).jpg"; done & shots=$!
      CREST_ISOLATED_SESSION=1 CREST_ISOLATED_PERSISTENCE_ID="$name" CREST_USE_IN_MEMORY_CREDENTIALS=1 "$bin" -ApplePersistenceIgnoreState YES >/dev/null 2>&1 & pid=$!
      wait $shots; sleep 6; kill $pid; wait $pid 2>/dev/null
      for f in "$size-$n"-*.jpg; do sips -Z 700 "$f" >/dev/null; emit "$f"; done
    else
      xcrun simctl io "$dev" recordVideo --codec h264 --force "$film" > film.err 2>&1 & rec=$!; sleep 2
      SIMCTL_CHILD_CREST_ISOLATED_SESSION=1 SIMCTL_CHILD_CREST_ISOLATED_PERSISTENCE_ID="$name" SIMCTL_CHILD_CREST_USE_IN_MEMORY_CREDENTIALS=1 xcrun simctl launch "$dev" "$id"
      sleep 12; kill -INT $rec; wait $rec; xcrun simctl terminate "$dev" "$id"; ls -l "$film"; emit "$film"
    fi
    ls "$dir" | tr '\n' ' '; echo "== $VERSION $KIND $size spaces, launch $n done"
  done
done
exit 0
