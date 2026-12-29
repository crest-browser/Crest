# Prints the id of an iPhone simulator, made here when the machine lists none.
for try in $(seq 20); do
  runtime=$(xcrun simctl list runtimes -j | python3 -c 'import json,sys; r=[x for x in json.load(sys.stdin)["runtimes"] if x["isAvailable"] and x["platform"]=="iOS"]; print(sorted(r,key=lambda x:[int(p) for p in x["version"].split(".")])[-1]["identifier"] if r else "")')
  [ -n "$runtime" ] && id=$(xcrun simctl create "Tests" "iPhone 17 Pro" "$runtime") && { echo "$id"; exit 0; }
  sleep 15
done
xcrun simctl list runtimes >&2; exit 1
