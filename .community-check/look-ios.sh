# Installs the built app in fresh iPhone and iPad simulators and runs the steps in each.
set -uo pipefail
here="$PWD/.community-check"; cd "$RUNNER_TEMP"; mkdir -p smoke out; ditto -x -k CrestMobile.zip smoke; app="$(find "$PWD/smoke" -maxdepth 1 -name '*.app' | head -1)"; sw_vers | tail -2
for t in ax pointer rec; do swiftc -O -o $t "$here/$t.swift" || exit 1; done
bundle=$(plutil -extract CFBundleIdentifier raw "$app/Info.plist"); echo "$app $bundle"; xcrun simctl list runtimes; xcrun simctl list devices available | grep -E "iPhone|iPad" | head -30
click() { at=$(./ax "$sim" find "$1" | sed -n "${2:-1}p"); [ -z "$at" ] && { echo "MISSING $1"; return 1; }; ./pointer click $at; sleep 3; }
state() { echo "STATE $VERSION $kind $1"; ./ax "$sim" state | grep -iE "Apple|Swift|GitHub|Linear|WebKit|SELECTED" | head -30; xcrun simctl io "$id" screenshot "out/$kind-$1.png" >/dev/null 2>&1; }
defaults write com.apple.iphonesimulator ConnectHardwareKeyboard -bool true
for kind in iPhone iPad; do
  id=$(xcrun simctl list devices available | grep -E "^ +$kind" | tail -1 | grep -oE '[0-9A-F-]{36}'); echo "=== $kind $(xcrun simctl list devices | grep "$id")"
  xcrun simctl boot "$id"; xcrun simctl bootstatus "$id" >/dev/null; open -a Simulator --args -CurrentDeviceUDID "$id"; sleep 12
  sim=$(pgrep -x Simulator | head -1); xcrun simctl install "$id" "$app"
  xcrun simctl spawn "$id" defaults write "$bundle.isolated.pins" crest.onboarding.completed -bool YES
  SIMCTL_CHILD_CREST_ISOLATED_SESSION=1 SIMCTL_CHILD_CREST_SUBSPACES_SESSION=1 SIMCTL_CHILD_CREST_ISOLATED_PERSISTENCE_ID=pins SIMCTL_CHILD_CREST_USE_IN_MEMORY_CREDENTIALS=1 xcrun simctl launch "$id" "$bundle"; sleep 20
  . "$here/steps-$STEPS.sh"
  xcrun simctl shutdown "$id"; sleep 3
done
