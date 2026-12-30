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
go alone 150 "$C/testAPictureIsAFileOnlyWhileItsTabIsOpenInAnUnprotectedStandardSpace"
go class 100 "$C"
go suite 8 CrestMobileTests
echo CRASHES; ls ~/Library/Logs/DiagnosticReports | head -40
f=$(ls -t ~/Library/Logs/DiagnosticReports/Crest*.ips 2>/dev/null | head -1)
[ -n "$f" ] && tail -n +2 "$f" | python3 -c 'import json,sys
c=json.load(sys.stdin); im=c["usedImages"]; print(c.get("exception"),c.get("asi"))
for t in c["threads"]:
  if t.get("triggered"):
    for f in t["frames"][:60]: print(im[f["imageIndex"]].get("name"),f.get("symbol"),f.get("symbolLocation"),f.get("sourceFile"),f.get("sourceLine"))'
exit 0
