# Builds the iPhone app and its tests as CI does, then repeats them and counts crashes.
set -uo pipefail
flags=(CODE_SIGNING_ALLOWED=NO ENABLE_TESTABILITY=YES 'SWIFT_ACTIVE_COMPILATION_CONDITIONS=$(inherited) CREST_TEST_FIXTURES')
base=(-project Crest.xcodeproj -scheme CrestMobile -configuration Release -derivedDataPath "$RUNNER_TEMP/dd")
xcodebuild build-for-testing "${base[@]}" -destination 'generic/platform=iOS Simulator' ARCHS=arm64 "${flags[@]}" > build.log 2>&1 || { echo BUILDFAILED; grep -E "error:" build.log | sort -u | head -40; tail -20 build.log; exit 1; }
runtime=$(xcrun simctl list runtimes -j | python3 -c 'import json,sys
r=[x for x in json.load(sys.stdin)["runtimes"] if x["isAvailable"] and x["platform"]=="iOS" and any(d["name"]=="iPhone 17 Pro" for d in x["supportedDeviceTypes"])]
print(max(r,key=lambda x:tuple(map(int,x["version"].split("."))))["identifier"])')
id=$(xcrun simctl create "Crest tests" "iPhone 17 Pro" "$runtime"); echo "runtime $runtime"
C=CrestMobileTests/MobileTabPictureArchiveTests
go() { # name iterations only
  xcodebuild test-without-building "${base[@]}" -destination "platform=iOS Simulator,id=$id" "-only-testing:$3" -test-iterations "$2" \
    -test-timeouts-enabled YES -default-test-execution-time-allowance 60 -maximum-test-execution-time-allowance 60 ARCHS=arm64 "${flags[@]}" > "$1.log" 2>&1
  echo "== $1: passed $(grep -c "^Test Case.*passed" "$1.log") failed $(grep -c "^Test Case.*failed" "$1.log") restarts $(grep -c "Restarting after" "$1.log") freed $(grep -c "freed pointer" "$1.log")"
  grep -B3 "Restarting after" "$1.log" | grep "^Test Case.*started" | sort | uniq -c
  grep -E "error:" "$1.log" | sort | uniq -c | cut -c1-300 | head -20
}
for n in 1 2 3 4 5 6 7 8 9 10; do go "class$n" 60 "$C"; done 2>&1 | grep -v ProcessSuspension
echo CRASHES
for f in $(ls ~/Library/Logs/DiagnosticReports/Crest*.ips 2>/dev/null | head -4); do echo "--- $f"; tail -n +2 "$f" | python3 -c 'import json,sys
c=json.load(sys.stdin); im=c["usedImages"]; print(c.get("exception"),c.get("asi"))
for n,t in enumerate(c["threads"]):
  fr=t["frames"]; print("thread",n,t.get("name"),t.get("queue"),"TRIGGERED" if t.get("triggered") else "")
  if t.get("triggered"):
    for f in fr[:12]+[None]+fr[-45:]: print("  ..." if f is None else "  %s %s %s"%(im[f["imageIndex"]].get("name"),f.get("symbol"),f.get("symbolLocation")))
  else:
    for f in fr[:9]: print("  ",im[f["imageIndex"]].get("name"),f.get("symbol"))'; done
for f in class*.log; do grep -q "freed pointer" $f && grep -n -B14 "freed pointer" $f | cut -c1-260; done
for f in class*.log; do grep -h "LEAK\|TASKFREE" $f | cut -c1-3000 | head -3; done
exit 0
