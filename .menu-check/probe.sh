# Runs every part of the probe against one built app, three copies at a time.
set -uo pipefail
here="$PWD/.menu-check"; cd "$RUNNER_TEMP"; ditto -x -k built/CrestSmoke.zip smoke; app="$PWD/smoke/CrestNativeCore.app"; xattr -cr "$app"
echo "BUILD $LABEL macOS $(sw_vers -productVersion)"; codesign -dv "$app" 2>&1 | grep -i flags
clang -dynamiclib -fobjc-arc -framework AppKit -arch arm64 -o probe.dylib "$here/probe.m" || exit 1
defaults write com.apple.CrashReporter DialogType none
one() { p=$1; id="probe-$p"; defaults write "com.pauldavis.crest.isolated.$id" crest.onboarding.completed -bool YES
  CREST_ISOLATED_SESSION=1 CREST_ISOLATED_PERSISTENCE_ID="$id" CREST_USE_IN_MEMORY_CREDENTIALS=1 CREST_SHOWCASE_SESSION=1 PROBE="$p" DYLD_INSERT_LIBRARIES="$PWD/probe.dylib" "$app/Contents/MacOS/CrestNativeCore" -ApplePersistenceIgnoreState YES > "$p.log" 2>&1 & pid=$!
  for _ in $(seq 60); do sleep 1; grep -q "PROBE RESULT" "$p.log" && break; kill -0 $pid 2>/dev/null || break; done
  if grep -q "frozen=YES" "$p.log"; then echo "cpu $(ps -o %cpu= -p $pid)" >> "$p.log"; sample $pid 1 5 -file "$p.txt" >/dev/null 2>&1; { echo "STACK"; sed -n '/Call graph/,/Total number/p' "$p.txt" | sed 's/^[ +!:|0-9]*//' | cut -c1-140 | awk '!s[$0]++' | head -${STACK:-110}; } >> "$p.log"; fi
  kill -9 $pid 2>/dev/null; echo "=== $LABEL $p"; grep -E "PROBE|^cpu" "$p.log" | cut -c1-200; [ $p = "${SHOWSTACK:-start-spin}" ] && sed -n '/^STACK/,$p' "$p.log"; grep -q "PROBE RESULT" "$p.log" || { sleep 8; echo "CRASHED OR SILENT $p"; r=$(ls -t ~/Library/Logs/DiagnosticReports/*Crest* 2>/dev/null | head -1); [ -n "$r" ] && python3 -I "$here/crash.py" "$r"; rm -f ~/Library/Logs/DiagnosticReports/*Crest*; }; grep -q "PROBE" "$p.log" || tail -5 "$p.log"; }
for p in ${PARTS:-start start-spin settings settings-spin page start-reduce start-reduce-spin settings-reduce settings-reduce-spin page-reduce}; do one $p > "out-$p" 2>&1; cat "out-$p"; done
exit 0
