# Switches Spaces with a CJK keyboard while a Start Page or Settings search field has the keys. APP is the app, LABEL names it.
set -uo pipefail
here="$PWD/.menu-check"; cd "$RUNNER_TEMP"; for t in ax pointer ime; do swiftc -o $t "$here/$t.swift" 2>/dev/null; done
sw_vers -productVersion
if [ -n "${TAG:-}" ]; then
  gh release download "$TAG" --repo crest-browser/Crest --pattern 'Installer-*.dmg' --dir dmg || exit 1
  hdiutil attach -nobrowse -readonly -mountpoint "$PWD/mnt" dmg/*.dmg >/dev/null; app=/Applications/Crest.app; ditto mnt/Crest.app "$app"; hdiutil detach "$PWD/mnt" >/dev/null
else ditto -x -k built/CrestSmoke.zip smoke; app="$PWD/smoke/CrestNativeCore.app"; xattr -cr "$app"; fi
echo "BUILD ${LABEL} $(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$app/Contents/Info.plist")"
key() { perl -e 'alarm 8; exec @ARGV' osascript -e "tell application \"System Events\" to $1" >/dev/null 2>&1; }
front() { perl -e 'alarm 8; exec @ARGV' osascript -e 'tell application "System Events" to set frontmost of (first process whose unix id is '"$pid"') to true' >/dev/null 2>&1; }
shot() { screencapture -x "$1.png"; sips -Z 1100 -s format jpeg -s formatOptions 55 "$1.png" --out "$1.jpg" >/dev/null; echo "SHOT $LABEL-$1 $(base64 -i "$1.jpg" | tr -d '\n')"; }
focus() { perl -e 'alarm 10; exec @ARGV' ./ax "$pid" state | grep FOCUSED | tr -s ' ' | tr '\n' ';'; }
start() { defaults write "com.pauldavis.crest.isolated.fz-$1" crest.onboarding.completed -bool YES
  open -n --env CREST_ISOLATED_SESSION=1 --env CREST_ISOLATED_PERSISTENCE_ID="fz-$1" --env CREST_USE_IN_MEMORY_CREDENTIALS=1 --env CREST_SHOWCASE_SESSION=1 "$app" --args "--user-data-dir=$PWD/profile-$1" --use-mock-keychain --no-first-run -ApplePersistenceIgnoreState YES
  sleep 15; pid=$(pgrep -f "^$app/Contents/MacOS/" | head -1); front; }
stop() { kill -9 "$pid"; sleep 2; }   # only the test copy this script started
cpu() { ps -o %cpu= -p "$pid" | tr -d ' '; }
# Frozen: accessibility gets no answer for 6 seconds, twice.
frozen() { for _ in 1 2; do perl -e 'alarm 6; exec @ARGV' osascript -e "tell application \"System Events\" to count windows of (first process whose unix id is $pid)" >/dev/null 2>&1 && return 1; done; return 0; }
round() { # name, keyboard, place, text
  start "$1"; ./ime select com.apple.keylayout.US >/dev/null
  if [ "$3" = settings ]; then key 'keystroke "," using command down'; sleep 4
    at=$(./ax "$pid" dump | grep -i "AXTextField" | grep -i search | head -1); echo "field $at"
    read -r x y w h <<< "$(echo "$at" | grep -oE '\([-0-9., ]+\)$' | tr -d '(),')"; ./pointer click $((${x%.*} + 40)) $((${y%.*} + ${h%.*} / 2)); sleep 1
  else key 'keystroke "t" using command down'; sleep 3; fi
  ./ime select "$2"; sleep 1; echo "keyboard $(./ime current)"
  [ -n "$4" ] && { key "keystroke \"$4\""; sleep 1; }
  echo "focus: $(focus)"; shot "$1-before"
  n=0; hung=no
  while [ $n -lt ${ROUNDS:-12} ]; do n=$((n + 1))
    key "$SWITCH"; sleep 1.5
    if frozen; then hung=yes; break; fi
    [ $n = 1 ] && { shot "$1-after1"; echo "focus after 1: $(focus)"; }
    key "$BACK"; sleep 1.5
    if frozen; then hung=yes; break; fi
    [ $n = 1 ] && echo "focus back: $(focus)"
    [ "$3" = settings ] && [ -n "${x:-}" ] && { ./pointer click $((${x%.*} + 40)) $((${y%.*} + ${h%.*} / 2)); sleep .4; }
    [ -n "$4" ] && { key "keystroke \"$4\""; sleep .7; }
  done
  echo "RESULT $LABEL $1 keyboard=$2 place=$3 text=${4:-none} switches=$n frozen=$hung cpu=$(cpu)"
  if [ $hung = yes ]; then sample "$pid" 2 -file s.txt >/dev/null 2>&1; awk '/Call graph/{p=1} /Total number/{p=0} p' s.txt | grep -E "prepareHosts|makeFirstResponder|updateNSView|setHidden|DeactivateTSM|print_cycle|SemaphoreI?|HIRunLoop|UpdateStack|textDidEnd|flushTransactions|receive|setEditable|rootView" | head -45 | cut -c1-230; echo "cpu again $(cpu)"; fi
  stop; }
./ime list
./ime enable "$PARENT"; ./ime enable "$MODE"; sleep 2; ./ime select "$MODE"; ./ime current; sleep 2
. "$here/rounds.sh"
exit 0
