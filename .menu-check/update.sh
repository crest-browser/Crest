# Installs one Development build, lets it update itself from the real feed, and looks at the update card at each step.
set -uo pipefail
here="$PWD/.menu-check"; cd "$RUNNER_TEMP"; swiftc -o ax "$here/ax.swift"; swiftc -o pointer "$here/pointer.swift"
gh release download "$FROM" --repo crest-browser/Crest --pattern 'Installer-*.dmg' --dir dmg || exit 1
hdiutil attach -nobrowse -readonly -mountpoint "$PWD/mnt" dmg/*.dmg >/dev/null; app=/Applications/Crest.app; ditto mnt/Crest.app "$app"; hdiutil detach "$PWD/mnt" >/dev/null
ver() { for k in CFBundleShortVersionString CFBundleVersion; do /usr/libexec/PlistBuddy -c "Print $k" "$app/Contents/Info.plist"; done | tr '\n' ' '; }
bid=$(/usr/libexec/PlistBuddy -c "Print CFBundleIdentifier" "$app/Contents/Info.plist")
first=$(ver); echo "START $bid $first"; codesign --verify --deep "$app" && echo "signature good"
defaults write "$bid" crest.onboarding.completed -bool YES
# The card is looked at from its first state, so nothing downloads by itself.
defaults write "$bid" SUAutomaticallyUpdate -bool NO; defaults write "$bid" SUEnableAutomaticChecks -bool NO
findpid() { pid=$(pgrep -f "^$app/Contents/MacOS/" | head -1); }
state() { echo "STATE $1"; ./ax "$pid" state; }
shot() { screencapture -x "$1.png"; sips -Z 1300 -s format jpeg -s formatOptions 60 "$1.png" --out "$1.jpg" >/dev/null; echo "SHOT $1 $(base64 -i "$1.jpg" | tr -d '\n')"; }
click() { at=$(./ax "$pid" find "$1" | head -1); [ -z "$at" ] && { echo "MISSING $1"; return 1; }; ./pointer click $at; sleep 1; }
key() { osascript -e 'tell application "System Events" to tell (first process whose unix id is '"$pid"') to set frontmost to true' -e "tell application \"System Events\" to $1"; }
has() { [ -n "$(./ax "$pid" find "$1" | head -1)" ]; }
open "$app"; sleep 25; findpid; echo "pid $pid"; state launched; shot launched
key 'keystroke "t" using command down'; sleep 2; key 'keystroke "example.com"'; key 'key code 36'; sleep 6
osascript -e 'tell application "System Events" to tell (first process whose unix id is '"$pid"') to click menu item "Check for Updates…" of menu 1 of menu bar item 2 of menu bar 1'; sleep 8
state offered; shot offered
click "Download Update" || click "Download"
for i in $(seq 1 90); do case $i in 1|3|6|10|16) state "downloading $i"; shot "downloading-$i";; esac; has "Restart and Update" && break; sleep 3; done
state ready; shot ready
old=$pid; click "Restart and Update"; for i in $(seq 1 60); do sleep 2; findpid; [ -n "$pid" ] && [ "$pid" != "$old" ] && break; [ $i = 2 ] && shot restarting; done
sleep 25; findpid; second=$(ver); echo "END $second pid $old then ${pid:-none}"; codesign --verify --deep "$app" && echo "signature good"
state updated; shot updated; ls ~/Library/Logs/DiagnosticReports 2>/dev/null
has "Example Domain" && echo "PASS the open tab came back" || echo "FAIL the open tab is missing"
[ "$first" != "$second" ] && [ -n "$pid" ] && [ "$pid" != "$old" ] && echo "PASS updated" || echo "FAIL not updated"
exit 0
