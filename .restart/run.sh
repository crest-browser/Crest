# A made-up person with 30 loaded tabs updates from OLD to 0.14.129 with the core under test. MODE real launches as installed, isolated as a test does.
set -uo pipefail
here="$PWD/.restart"; w="$RUNNER_TEMP/w"; mkdir -p "$w"; cd "$w"; bad=0; : > web.log; sw_vers -productVersion
no() { echo "FAIL $*"; bad=1; }
get() { gh release download "$1" --dir "dl-$2" --pattern 'Installer-*.dmg' || exit 1; mkdir -p mnt "$2"; hdiutil attach -nobrowse -readonly -quiet -mountpoint mnt dl-$2/Installer-*.dmg; ditto mnt/Crest.app "$2/Crest.app"; hdiutil detach -quiet mnt; }
plain() { xattr -cr "$1"; codesign --force --deep --sign - "$1" 2>&1 | tail -1; }
get "$OLD" old; get "$BASE" new
lib=$(find new/Crest.app -name 'CrestCore.Native.dylib' | head -1); echo "core in the app: $lib"; cp "$RUNNER_TEMP/core/CrestCore.Native.dylib" "$lib"; plain new/Crest.app
[ "$MODE" = real ] && plain old/Crest.app
app=/private/tmp/crest-app/Crest.app; use() { rm -rf /tmp/crest-app; mkdir -p /tmp/crest-app; ditto "$1/Crest.app" "$app"; label=$1; /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$app"; }
for t in ax pointer; do swiftc -O -o $t "$here/$t.swift" || exit 1; done; python3 "$here/heavy.py" web.log & sleep 1
if [ "$MODE" = real ]; then f="$HOME/Library/Application Support/Crest"; domain=com.pauldavis.crest; envs=(); else
  f="$HOME/Library/Application Support/Crest/ControlPlane/Isolated/$(printf %s restart | shasum -a 256 | cut -d' ' -f1)"; domain=com.pauldavis.crest.isolated.restart; envs=(--env CREST_ISOLATED_SESSION=1 --env CREST_ISOLATED_PERSISTENCE_ID=restart --env CREST_USE_IN_MEMORY_CREDENTIALS=1); fi
defaults write $domain crest.onboarding.completed -bool YES
key() { osascript -e 'tell application "System Events" to set frontmost of (first process whose unix id is '"$pid"') to true' -e "tell application \"System Events\" to $1"; }
shot() { screencapture -x "$1.png"; sips -Z 1300 -s format jpeg -s formatOptions 55 "$1.png" --out "$1.jpg" >/dev/null; echo "SHOT $OLD-$MODE-$1 $(base64 -i "$1.jpg" | tr -d '\n')"; }
roles() { osascript -e 'tell application "System Events" to get subrole of windows of (first process whose unix id is '"${pid:-0}"')' 2>/dev/null; }
memory() { echo "  $label $1: $(pgrep -f "^$app/Contents" | wc -l | xargs) processes, $(for p in $(pgrep -f "^$app/Contents"); do sudo footprint $p 2>/dev/null | grep -m1 'phys_footprint:' | awk '{print $2, $3}'; done | awk '{ m = $1; if ($2 == "KB") m /= 1024; if ($2 == "GB") m *= 1024; s += m } END { print int(s) " MB" }')"; }
launch() { : > web.log; open -n ${envs[@]+"${envs[@]}"} "$app" --args --use-mock-keychain --no-first-run -ApplePersistenceIgnoreState YES; pid=
  for _ in $(seq 60); do pid=$(pgrep -f "^$app/Contents/MacOS/" | head -1); [ -n "$pid" ] && [ -n "$(roles)" ] && break; sleep 1; done
  [ -n "$pid" ] || { no "$1: no window"; ps -axo command | grep "[C]rest.app" | head -3; shot "$1-none"; exit 1; }; echo "START $1 ($label): windows $(roles)"
  if roles | grep -q AXDialog; then echo "  asked to reopen the pages, answered Reopen"; sleep 1; key 'key code 36'; fi; }
asked() { echo "  $1: pages asked for $(wc -l < web.log | xargs), different $(awk '{print $2}' web.log | sort -u | wc -l | xargs): $(awk '{print $2}' web.log | sort -V | uniq | tr '\n' ' ' | cut -c1-200)"; }
want() { n=$(awk '{print $2}' web.log | sort -u | wc -l | xargs); all=$(wc -l < web.log | xargs); [ "$n" = "$2" ] && [ "$all" = "$2" ] && echo "  PASS $1: $2 pages" || no "$1: wanted $2 pages, got $n ($all requests)"; }
quit() { key 'keystroke "q" using command down'; for _ in $(seq 40); do kill -0 "$pid" 2>/dev/null || { sleep 2; return; }; sleep 1; done; no "did not quit"; shot stuck; pkill -9 -f "^$app/Contents"; sleep 2; }
where() { if [ "$1" = older ]; then d=$(find "$f" -name session.sqlite | head -1); dirname "$d"; else d=$(find "$f" -name spaces.sqlite | head -1); dirname "$(dirname "$d")"; fi; }
see() { python3 "$here/check.py" "$1" "$(where $1)" --save "$2.json" | tr '\n' ' '; echo; }
kept() { python3 "$here/check.py" kept "$1.json" "$2.json" | sed 's/^/  /'; [ "${PIPESTATUS[0]}" = 0 ] && echo "  PASS every tab kept: $1 to $2" || no "tabs differ: $1 to $2"; }
tabs() { for i in $(seq "$1" "$2"); do key 'keystroke "t" using command down'; sleep 1; key "keystroke \"127.0.0.1:8123/t/$i\""; sleep 0.3; key 'key code 36'; sleep 2; done; }
pick() { p=$(./ax "$pid" find "$1" | head -1); [ -n "$p" ] && ./pointer click $p && echo "  clicked $1 at $p" || no "$1 not found"; sleep 3; }
frames() { osascript -e 'tell application "System Events" to get {position, size} of windows of (first process whose unix id is '"$pid"')'; }
settings() { key 'keystroke "," using command down'; sleep 5; }

one=1; [ "$MODE" = real ] && one=0   # A real launch opens on the Start Page unless told otherwise, a test one on the last tab.
case "$OLD" in v0.14.0) form=older;; *) form=show;; esac
use old; launch first; sleep 12; shot first; tabs 1 30; sleep 8; asked "opened by hand"; want "opened by hand" 30; memory "30 tabs opened by hand"; frames; quit; see $form a
use old; launch old-restart; sleep 60; asked "restart of the old version"; memory "60 s after a restart"; shot old-restart; quit; see $form b
use new; launch update; sleep 5; memory "5 s after the update"; sleep 25; memory "30 s"; sleep 30; asked "first start after the update"; want "first start after the update" $one; memory "60 s"; frames; shot update; see show c; kept b c
: > web.log; pick "Tab 28"; asked "Tab 28 selected"; pick "Tab 27"; asked "Tab 27 selected too"; shot picked; quit
launch restart; sleep 60; asked "second start"; want "second start" $one; memory "60 s after a restart"; shot restart
settings; shot settings-off; ./ax "$pid" find "When Crest opens" | grep -q . && echo "  PASS When Crest opens is shown" || no "When Crest opens is not shown"
pkill -9 -f "^$app/Contents"; sleep 3; launch forced; sleep 20; asked "after a forced end"; want "after a forced end" $one; see show d; kept c d
settings; pick reopen-loaded-tabs; shot settings-on; key 'keystroke "w" using command down'; sleep 2; : > web.log; pick "Tab 26"; pick "Tab 25"; pick "Tab 24"; asked "three more selected"; quit
launch on; sleep 60; asked "reopening turned on"; n=$(awk '{print $2}' web.log | sort -u | wc -l | xargs); [ "$n" -ge 3 ] && echo "  PASS turned on, $n loaded tabs load again" || no "turned on, only $n loaded"; memory "60 s, turned on"; shot on; quit; see show e; kept d e
ls "$HOME/Library/Logs/DiagnosticReports" 2>/dev/null | grep -i crest | sed 's/^/CRASH /'
[ $bad = 0 ] && echo "RESULT PASS" || { echo "RESULT FAIL"; exit 1; }
