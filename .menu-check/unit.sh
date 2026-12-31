set -uo pipefail
if [ "$1" = mac ]; then scheme=Crest; dest='platform=macOS,arch=arm64'; else
  scheme=CrestMobile; id=$(xcrun simctl list devices available | grep -E "iPhone" | grep -oE "[0-9A-F-]{36}" | tail -1); dest="platform=iOS Simulator,id=$id"; fi
common=(-project Crest.xcodeproj -scheme "$scheme" -configuration Debug -destination "$dest" -derivedDataPath "$RUNNER_TEMP/dd" ARCHS=arm64
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= PROVISIONING_PROFILE_SPECIFIER= CODE_SIGN_ENTITLEMENTS= ENABLE_TESTABILITY=YES
  'SWIFT_ACTIVE_COMPILATION_CONDITIONS=$(inherited) CREST_TEST_FIXTURES')
mise run lint:swift > lint.log 2>&1 && echo "LINT OK" || { echo "LINT FAILED"; tail -40 lint.log; }; python3 .config/mise/tasks/notes/check.py > /dev/null 2>&1; mise run notes:check 2>&1 | tail -3
xcodebuild build-for-testing "${common[@]}" > build.log 2>&1 || { echo BUILDFAILED; grep -E "error:" build.log | sort -u | head -80; tail -20 build.log; exit 1; }
xcodebuild test-without-building "${common[@]}" -test-timeouts-enabled YES -default-test-execution-time-allowance 60 -maximum-test-execution-time-allowance 60 > test.log 2>&1
echo RESULT; grep -E "error:|Executed .* tests|Restarting after|failed on|TEST .*(FAILED|SUCCEEDED)" test.log | sort | uniq -c | cut -c1-600 | tail -150; tail -5 test.log
exit 0
