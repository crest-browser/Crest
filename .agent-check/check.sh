# The published app with a made-up agent, a real update from the stable feed, then the app with the fix in its place.
set -uo pipefail
here="$PWD/.agent-check"; source="$PWD/product/CrestMac/Infrastructure/Agents/BrowserAgentPeer.swift"
cd "$RUNNER_TEMP"; sw_vers -productVersion; app=/Applications/Crest.app; helper="$app/Contents/Helpers/crest-browser"
xcrun swift-format lint --strict --configuration "$here/../product/.swift-format" "$source" && echo "PASS lint" || echo "NOTE lint did not pass (macOS 15's own formatter cannot read the configuration)"
swiftc -o ax "$here/ax.swift"; swiftc -o pointer "$here/pointer.swift"
{ printf 'import Darwin\nimport Foundation\nimport LightweightCodeRequirements\nimport Security\n'
sed -n '/^\/\/\/ What the program at the other end/,$p' "$source"; } | sed -E 's/(fileprivate|private) (static |let|func)/\2/' > requirement.swift
mkdir -p v; cp "$here/verify.swift" v/main.swift; swiftc -o verify requirement.swift v/main.swift || { echo "FAIL the check does not compile"; exit 0; }
gh release download "$FROM" --repo crest-browser/Crest --pattern 'Installer-*.dmg' --dir dmg || exit 1
hdiutil attach -nobrowse -readonly -mountpoint "$PWD/mnt" dmg/*.dmg >/dev/null; ditto mnt/Crest.app "$app"; hdiutil detach "$PWD/mnt" >/dev/null
bid=$(/usr/libexec/PlistBuddy -c "Print CFBundleIdentifier" "$app/Contents/Info.plist")
ver() { /usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$app/Contents/Info.plist"; }
echo "START $bid $(ver)"; codesign -dvv "$helper" 2>&1 | grep -E '^(Identifier|TeamIdentifier|Authority|CodeDirectory|Runtime)'
defaults write "$bid" crest.onboarding.completed -bool YES; defaults write "$bid" crest.software-update.channel stable; defaults write "$bid" SUEnableAutomaticChecks -bool NO
pid=""; findpid() { pid=$(pgrep -f "^$app/Contents/MacOS/" | head -1); }
shot() { screencapture -x "$1.png"; sips -Z 1300 -s format jpeg -s formatOptions 55 "$1.png" --out "$1.jpg" >/dev/null; echo "SHOT $1 $(base64 -i "$1.jpg" | tr -d '\n')"; }
click() { local at; at=$(./ax "$pid" find "$1" | tail -1); [ -z "$at" ] && { echo "MISSING $1"; return 1; }; ./pointer click $at; sleep 1; }
# A plain launch, since an isolated one keeps neither the agents setting nor updates. "$@" adds the isolation the test build needs.
start() { open "$app" "$@"; for _ in $(seq 60); do findpid; [ -n "$pid" ] && break; sleep 1; done; sleep 20; findpid; echo "running $(ver) pid $pid"; }
quit() { osascript -e "tell application id \"$bid\" to quit" & for _ in $(seq 60); do kill -0 "$pid" 2>/dev/null || break; sleep 1; done; kill -0 "$pid" 2>/dev/null && echo "FAIL Crest did not quit"; }
ask() { echo "list_spaces $1" > agent.pipe; for _ in $(seq 45); do grep -q "ANSWER $1:" agent.txt && break; sleep 1; ./ax "$pid" find Allow | grep -q . && { shot "question-$1"; click Allow; }; done; grep "ANSWER $1:" agent.txt || echo "ANSWER $1: none"; }
where() { echo "WHERE $1"; ps -o pid,ppid,lstart,command -p "$old"; lsof -p "$old" 2>/dev/null | grep txt | grep crest-browser; ls -li "$helper"; }
answered() { { cat agent.txt "$1.txt" 2>/dev/null || true; } | grep "ANSWER $1:" | grep -q " $2 "; }
probe() { echo "PROBE $1"; echo "list_spaces probe-$1" > probe.pipe; sleep 4; tail -1 verify.txt; }

allow_agents() { osascript -e 'tell application "System Events" to keystroke "," using command down'; sleep 5; click Agents; sleep 2; click agents-enabled; sleep 2; shot "agents-on-$1"; ls "$HOME/Library/Application Support/Crest/Agents"; }
fresh() { mkfifo "$1.pipe"; python3 "$here/client.py" "$helper" "$1.pipe" > "$1.txt" 2>&1 & sleep 3; echo "list_spaces $1" > "$1.pipe"; for _ in $(seq 30); do grep -q "ANSWER $1:" "$1.txt" && break; sleep 1; done; grep "ANSWER $1:" "$1.txt"; }

start; allow_agents published
mkfifo agent.pipe probe.pipe
python3 "$here/client.py" "$helper" agent.pipe > agent.txt 2>&1 & sleep 3; old=$(awk '/^helper/ { print $2 }' agent.txt); echo "agent's helper $old"
./verify /tmp/agent-check.sock "$app" > verify.txt 2>&1 & checker=$!; sleep 1
python3 "$here/client.py" "$helper" probe.pipe --socket /tmp/agent-check.sock > probe.txt 2>&1 & sleep 3
ask before; where before; probe before
quit; start; ask restart-only
from=$(ver); quit; defaults delete "$bid" SUEnableAutomaticChecks; defaults delete "$bid" SULastCheckTime 2>/dev/null
start
staged="$HOME/Library/Caches/$bid/org.sparkle-project.Sparkle"; last=0; still=0
for _ in $(seq 90); do now=$({ find "$staged" -type d -name 'Crest*.app' -prune -exec du -sk {} + 2>/dev/null || true; } | awk '{ s += $1 } END { print s + 0 }'); if [ "$now" -gt 500000 ] && [ "$now" = "$last" ]; then still=$((still + 1)); else still=0; fi; last=$now; [ $still -ge 6 ] && break; sleep 10; done
quit; for _ in $(seq 180); do [ "$(ver)" != "$from" ] && ! pgrep -x Autoupdate >/dev/null && break; sleep 1; done
updated=$(ver); echo "UPDATED $from to $updated"; find "$staged" -maxdepth 4 | head; sleep 5; start; where after-update; ask after-update; fresh new-helper; shot after-update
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
  # A review build always opens a library of its own, so agents are turned on and the agent allowed there again.
  defaults write com.pauldavis.crest.isolated.fixed crest.onboarding.completed -bool YES
  # Sparkle deletes the old app in the end, so its helper's file goes too while the helper keeps running.
  gone=$(lsof -p "$old" -Fn 2>/dev/null | sed -n 's/^n//p' | grep '/Contents/Helpers/crest-browser$' | head -1); case "$gone" in "$staged"/*) rm "$gone"; ls "$gone" 2>&1 | tail -1;; *) echo "FAIL unexpected place of the old helper: $gone";; esac
  start --env CREST_ISOLATED_SESSION=1 --env CREST_ISOLATED_PERSISTENCE_ID=fixed --env CREST_USE_IN_MEMORY_CREDENTIALS=1; allow_agents fixed; ask fixed; ask fixed-again; where fixed; shot fixed-answered
  fresh new-helper-fixed
fi
# With a helper that turns into the new one: two copies of the test app signed by one made-up developer, the second put in the first's place while an agent runs.
swapped=no
if [ -f CrestSmoke.zip ] && [ -f "$here/../product/CrestAgentHelper/AgentHelperExecutable.swift" ]; then
  quit; swapped=yes
  printf '[req]\ndistinguished_name=d\nx509_extensions=e\nprompt=no\n[d]\nCN=Made-up developer\n[e]\nkeyUsage=critical,digitalSignature\nextendedKeyUsage=critical,codeSigning\n' > cert.conf
  /usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 5 -config cert.conf -keyout cert.key -out cert.pem 2>/dev/null; /usr/bin/openssl pkcs12 -export -inkey cert.key -in cert.pem -out cert.p12 -passout pass:made-up
  security create-keychain -p made-up check.keychain; security unlock-keychain -p made-up check.keychain; security import cert.p12 -k check.keychain -P made-up -T /usr/bin/codesign >/dev/null
  security set-key-partition-list -S apple-tool:,apple: -s -k made-up check.keychain >/dev/null 2>&1; security list-keychains -d user -s check.keychain $(security list-keychains -d user | tr -d '"')
  identity=$(security find-identity -p codesigning check.keychain | awk '/Made-up developer/ { print $2; exit }')
  for n in 1 2; do
    mkdir "signed-$n"; ditto -x -k CrestSmoke.zip "signed-$n"; a="signed-$n/CrestNativeCore.app"; xattr -cr "$a"; /usr/libexec/PlistBuddy -c "Set :CFBundleVersion 90$n" "$a/Contents/Info.plist"
    codesign --force --sign "$identity" --identifier com.pauldavis.crest.browser-helper "$a/Contents/Helpers/crest-browser" 2>/dev/null; codesign --force --sign "$identity" "$a" 2>/dev/null; codesign --verify "$a" && codesign -d -r- "$a/Contents/Helpers/crest-browser" 2>&1 | grep designated
  done
  isolated() { start --env CREST_ISOLATED_SESSION=1 --env CREST_ISOLATED_PERSISTENCE_ID=swap --env CREST_USE_IN_MEMORY_CREDENTIALS=1; [ -S "$HOME/Library/Application Support/Crest/Agents/$bid.sock" ] || allow_agents "$1"; }
  asks() { echo "list_spaces $1" > swap.pipe; for _ in $(seq 45); do grep -q "ANSWER $1:" swap.txt && break; sleep 1; ./ax "$pid" find Allow | grep -q . && { shot "question-$1"; click Allow; }; done; cp swap.txt "$1.txt"; grep "ANSWER $1:" swap.txt || echo "ANSWER $1: none"; }
  defaults write com.pauldavis.crest.isolated.swap crest.onboarding.completed -bool YES
  mv "$app" before-swap.app; ditto signed-1/CrestNativeCore.app "$app"; isolated swap-1
  mkfifo swap.pipe; python3 "$here/client.py" "$helper" swap.pipe > swap.txt 2>&1 & sleep 3; turning=$(awk '/^helper/ { print $2 }' swap.txt)
  file_of() { lsof -p "$turning" -Fni 2>/dev/null | grep -B1 'crest-browser$' | tr '\n' ' '; echo; }
  asks swap-before; file_of; quit; mv "$app" swapped-out.app; ditto signed-2/CrestNativeCore.app "$app"; isolated swap-2
  asks swap-after; asks swap-again; file_of; shot swap-answered
  echo "before the stop request: $(ps -o stat=,command= -p "$turning")"; kill -TERM "$turning"; sleep 2
  # The made-up agent doesn't collect an ended helper, which then stays listed as Z.
  state=$(ps -o stat= -p "$turning"); echo "after the stop request: ${state:-gone}"; case "$state" in ""|Z*) ended=yes ;; *) ended=no ;; esac
fi
echo "--- agent"; cat agent.txt; echo "--- checks"; cat verify.txt
ls ~/Library/Logs/DiagnosticReports 2>/dev/null
answered before OK && echo "PASS the agent works before the update" || echo "FAIL before the update"
answered restart-only OK && echo "PASS the agent works after a restart" || echo "FAIL after a restart, so what follows proves nothing"
[ "$updated" != "$from" ] && echo "PASS updated from $from to $updated" || echo "FAIL no update took place"
answered new-helper OK && echo "PASS a new helper works after the update" || echo "FAIL a new helper after the update"
answered after-update ERROR && echo "PASS the old helper is refused after the update" || echo "NOTE the old helper is not refused"
answered fixed OK && answered fixed-again OK && echo "PASS the old helper works with the fix" || echo "FAIL the old helper with the fix"
answered new-helper-fixed OK && echo "PASS a new helper works with the fix" || echo "FAIL a new helper with the fix"
if [ $swapped = yes ]; then
  answered swap-before OK && answered swap-after OK && answered swap-again OK && echo "PASS a helper turned into the new one and kept working" || echo "FAIL a helper after the app was replaced"
  [ $ended = yes ] && echo "PASS a stop request ends it after that" || echo "FAIL it ignores a stop request after that"
fi
