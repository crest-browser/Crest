# The published app with a made-up agent, a real update from the stable feed, then the app with the fix in its place.
set -uo pipefail
here="$PWD/.agent-check"; source="$PWD/product/CrestMac/Infrastructure/Agents/BrowserAgentPeer.swift"
cd "$RUNNER_TEMP"; sw_vers -productVersion; app=/Applications/Crest.app; helper="$app/Contents/Helpers/crest-browser"
swiftc -o ax "$here/ax.swift"; swiftc -o pointer "$here/pointer.swift"
{ printf 'import Darwin\nimport Foundation\nimport LightweightCodeRequirements\nimport Security\n'
  echo 'struct BrowserAgentPeer {'; sed -n '/When `processID` started, in microseconds/,/^    \/\/\/ The running code of process/p' "$source"; echo '}'
  sed -n '/^\/\/\/ What the program at the other end/,$p' "$source"; } | sed -E 's/(fileprivate|private) (static |let|func)/\2/' > requirement.swift
mkdir -p v; cp "$here/verify.swift" v/main.swift; swiftc -o verify requirement.swift v/main.swift || { echo "FAIL the check does not compile"; exit 0; }
gh release download "$FROM" --repo crest-browser/Crest --pattern 'Installer-*.dmg' --dir dmg || exit 1
hdiutil attach -nobrowse -readonly -mountpoint "$PWD/mnt" dmg/*.dmg >/dev/null; ditto mnt/Crest.app "$app"; hdiutil detach "$PWD/mnt" >/dev/null
bid=$(/usr/libexec/PlistBuddy -c "Print CFBundleIdentifier" "$app/Contents/Info.plist")
ver() { /usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$app/Contents/Info.plist"; }
echo "START $bid $(ver)"; codesign -dvv "$helper" 2>&1 | grep -E '^(Identifier|TeamIdentifier|Authority|CodeDirectory|Runtime)'
defaults write "$bid" crest.onboarding.completed -bool YES; defaults write "$bid" SUEnableAutomaticChecks -bool NO
pid=""; findpid() { pid=$(pgrep -f "^$app/Contents/MacOS/" | head -1); }
shot() { screencapture -x "$1.png"; sips -Z 1300 -s format jpeg -s formatOptions 55 "$1.png" --out "$1.jpg" >/dev/null; echo "SHOT $1 $(base64 -i "$1.jpg" | tr -d '\n')"; }
click() { local at; at=$(./ax "$pid" find "$1" | tail -1); [ -z "$at" ] && { echo "MISSING $1"; return 1; }; ./pointer click $at; sleep 1; }
start() { open "$app" --env CREST_USE_IN_MEMORY_CREDENTIALS=1; for _ in $(seq 60); do findpid; [ -n "$pid" ] && break; sleep 1; done; sleep 20; findpid; echo "running $(ver) pid $pid"; }
quit() { osascript -e "tell application id \"$bid\" to quit" & for _ in $(seq 60); do kill -0 "$pid" 2>/dev/null || break; sleep 1; done; kill -0 "$pid" 2>/dev/null && echo "FAIL Crest did not quit"; }
ask() { echo "list_spaces $1" > agent.pipe; for _ in $(seq 45); do grep -q "ANSWER $1:" agent.txt && break; sleep 1; ./ax "$pid" find Allow | grep -q . && { shot "question-$1"; click Allow; }; done; grep "ANSWER $1:" agent.txt || echo "ANSWER $1: none"; }
where() { echo "WHERE $1"; ps -o pid,ppid,lstart,command -p "$old"; lsof -p "$old" 2>/dev/null | grep txt | grep crest-browser; ls -li "$helper"; }
answered() { grep "ANSWER $1:" agent.txt | grep -q " $2 "; }
probe() { echo "PROBE $1"; echo "list_spaces probe-$1" > probe.pipe; sleep 4; tail -1 verify.txt; }

start
osascript -e 'tell application "System Events" to keystroke "," using command down'; sleep 5; click Agents; sleep 2; ./ax "$pid" state | head -60; click agents-enabled; sleep 2; shot agents-on
mkfifo agent.pipe probe.pipe
python3 "$here/client.py" "$helper" agent.pipe > agent.txt 2>&1 & sleep 3; old=$(awk '/^helper/ { print $2 }' agent.txt); echo "agent's helper $old"
./verify /tmp/agent-check.sock "$app" > verify.txt 2>&1 & checker=$!; sleep 1
python3 "$here/client.py" "$helper" probe.pipe --socket /tmp/agent-check.sock > probe.txt 2>&1 & sleep 3
ask before; where before; probe before
quit; start; ask restart-only
from=$(ver); defaults write "$bid" SUEnableAutomaticChecks -bool YES; defaults write "$bid" SUAutomaticallyUpdate -bool YES; defaults delete "$bid" SULastCheckTime 2>/dev/null
quit; start
staged="$HOME/Library/Caches/$bid/org.sparkle-project.Sparkle"; last=0; still=0
for _ in $(seq 90); do now=$({ find "$staged" -type d -name 'Crest*.app' -prune -exec du -sk {} + 2>/dev/null || true; } | awk '{ s += $1 } END { print s + 0 }'); if [ "$now" -gt 500000 ] && [ "$now" = "$last" ]; then still=$((still + 1)); else still=0; fi; last=$now; [ $still -ge 6 ] && break; sleep 10; done
quit; for _ in $(seq 180); do [ "$(ver)" != "$from" ] && ! pgrep -x Autoupdate >/dev/null && break; sleep 1; done
echo "UPDATED $from to $(ver)"; find "$staged" -maxdepth 4 | head; sleep 5; start; where after-update; ask after-update; shot after-update
kill $checker; ./verify /tmp/agent-check.sock "$app" >> verify.txt 2>&1 & sleep 1; probe after-update
# Programs that must stay out: a copy of the helper anyone could sign, and another developer's program.
cp "$helper" forged; codesign --force --sign - --identifier com.pauldavis.crest.browser-helper forged; mkfifo forged.pipe
python3 "$here/client.py" "$PWD/forged" forged.pipe --socket /tmp/agent-check.sock > forged.txt 2>&1 & sleep 3; echo "list_spaces forged" > forged.pipe; sleep 4; echo "FORGED $(tail -1 verify.txt)"
other=$(command -v node); codesign -dvv "$(readlink -f "$other")" 2>&1 | grep -E '^(Identifier|TeamIdentifier|Authority=Dev)'
"$other" -e 'require("net").connect("/tmp/agent-check.sock").on("close", () => process.exit()).on("error", () => process.exit()); setTimeout(() => process.exit(), 4000)'; sleep 1; echo "OTHER $(tail -1 verify.txt)"
# A genuine helper copied elsewhere and started later by another program, and a program that connects and then becomes the helper.
cp "$helper" copied; mkfifo copied.pipe; python3 "$here/client.py" "$PWD/copied" copied.pipe --socket /tmp/agent-check.sock > copied.txt 2>&1 & sleep 3; echo "list_spaces copied" > copied.pipe; sleep 4; echo "COPIED $(tail -1 verify.txt)"
./verify /tmp/agent-swap.sock "$app" slow > swap.txt 2>&1 & sleep 1
python3 -c 'import os, socket, sys; s = socket.socket(socket.AF_UNIX); s.connect("/tmp/agent-swap.sock"); s.set_inheritable(True); os.execv(sys.argv[1], [sys.argv[1], "mcp"])' "$helper" < <(sleep 6); echo "SWAPPED $(tail -1 swap.txt)"
if [ -f CrestSmoke.zip ]; then
  quit; cp "$helper" signed-helper; ditto -x -k CrestSmoke.zip fixed; mv "$app" replaced.app; ditto fixed/CrestNativeCore.app "$app"; xattr -cr "$app"
  # The released helper inside the test app, as in a release.
  cp signed-helper "$helper"; codesign --force --sign - "$app"; codesign --verify "$app" && codesign -dvv "$helper" 2>&1 | grep '^TeamIdentifier'
  defaults write "$bid" SUEnableAutomaticChecks -bool NO
  start; shot fixed; ask fixed; ask fixed-again; where fixed; shot fixed-answered
  mkfifo new.pipe; python3 "$here/client.py" "$helper" new.pipe > new.txt 2>&1 & sleep 3; echo "list_spaces new" > new.pipe; sleep 10; cat new.txt
fi
echo "--- agent"; cat agent.txt; echo "--- checks"; cat verify.txt
ls ~/Library/Logs/DiagnosticReports 2>/dev/null
answered before OK && echo "PASS the agent works before the update" || echo "FAIL before the update"
answered restart-only OK && echo "PASS the agent works after a restart" || echo "NOTE the agent fails after a restart"
answered after-update ERROR && echo "PASS reproduced: refused after the update" || echo "NOTE not reproduced"
answered fixed OK && echo "PASS the same helper works with the fix" || echo "FAIL with the fix"
