# Moves a made-up 0.14.0 library to a newer published Crest, goes back, and updates again.
set -uo pipefail
here="$PWD/.menu-check"; w="$RUNNER_TEMP/w"; mkdir -p "$w"; cd "$w"; bad=0
no() { echo "FAIL $*"; bad=1; }
get() { gh release download "$1" --dir "dl-$2" --pattern 'Installer-*.dmg' || exit 1; mkdir -p mnt "$2"; hdiutil attach -nobrowse -readonly -quiet -mountpoint mnt dl-$2/Installer-*.dmg; ditto mnt/Crest.app "$2/Crest.app"; hdiutil detach -quiet mnt
  echo "APP $2 $(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$2/Crest.app/Contents/Info.plist") build $(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$2/Crest.app/Contents/Info.plist")"; }
get "$OLD" old; get "$NEW" new
folder() { echo "$HOME/Library/Application Support/Crest/ControlPlane/Isolated/$(printf %s "$1" | shasum -a 256 | cut -d' ' -f1)"; }
setup() { f=$(folder "$1"); rm -rf "$f"; mkdir -p "$f"; python3 -c "import lzma,shutil,sys; shutil.copyfileobj(lzma.open(sys.argv[1]), open(sys.argv[2], \"wb\"))" "$here/$2.sqlite.xz" "$f/session.sqlite"; defaults write "com.pauldavis.crest.isolated.$1" crest.onboarding.completed -bool YES; name=$1; }
start() { open -n --env CREST_ISOLATED_SESSION=1 --env "CREST_ISOLATED_PERSISTENCE_ID=$name" --env CREST_USE_IN_MEMORY_CREDENTIALS=1 "$w/$1/Crest.app" --args -ApplePersistenceIgnoreState YES; }
pidof_() { pgrep -f "^$w/$1/Crest.app/Contents/MacOS/" | head -1; }
windows() { osascript -e 'tell application "System Events" to count windows of (first process whose unix id is '"$1"')' 2>/dev/null; }
launch() { local t0=$SECONDS n; start "$1"; for _ in $(seq 120); do pid=$(pidof_ "$1"); [ -n "$pid" ] && n=$(windows "$pid") && [ "${n:-0}" -gt 0 ] && break; sleep 1; done
  [ -n "${pid:-}" ] && [ "${n:-0}" -gt 0 ] || no "$name: $1 showed no window"; echo "  $name: $1 showed a window after $((SECONDS - t0)) s"; sleep 3
  # After a launch that ended early Crest asks whether to reopen the pages; Return is Reopen.
  if osascript -e 'tell application "System Events" to get subrole of windows of (first process whose unix id is '"$pid"')' | grep -q AXDialog; then echo "  asked to reopen the pages"; front 'key code 36'; sleep 3
    osascript -e 'tell application "System Events" to get subrole of windows of (first process whose unix id is '"$pid"')' | grep -q AXStandardWindow || no "$name: no browser window after Reopen"; fi
  sleep 12
  echo "  memory $(ps -axo rss,command | grep "$w/$1/Crest.app" | grep -v grep | awk '{ s += $1 } END { print int(s/1024) " MB in " NR " processes" }')"
  echo "  main process $(sudo footprint "$pid" 2>/dev/null | grep -i 'phys_footprint' | tr -s ' \n' ' ')"; }
front() { osascript -e 'tell application "System Events" to set frontmost of (first process whose unix id is '"$pid"') to true' -e "tell application \"System Events\" to $1"; }
quit() { front 'keystroke "q" using command down'; for _ in $(seq 40); do kill -0 "$pid" 2>/dev/null || { sleep 2; return; }; sleep 1; done; no "$name: did not quit"; kill -9 "$pid"; sleep 2; }
shot() { screencapture -x "$1.png"; sips -Z 1100 -s format jpeg -s formatOptions 50 "$1.png" --out "$1.jpg" >/dev/null; echo "SHOT $1 $(base64 -i "$1.jpg" | tr -d '\n')"; }
# 0.14.75 and later keep the Library folder; 0.14.0 reads and writes session.sqlite itself.
case "$OLD" in v0.14.0) oldsee=older;; *) oldsee=show;; esac
see() { python3 "$here/check.py" "$1" "$f" --save "$2.json"; }
same() { echo "COMPARE $1 -> $2"; python3 "$here/check.py" same "$1.json" "$2.json"; [ "${3:-}" = expected ] || python3 "$here/check.py" kept "$1.json" "$2.json" || no "$1 and $2 differ"; }
whole() { for d in "$f"/Library/*.sqlite "$f/session.sqlite"; do [ -f "$d" ] && echo "  $(basename "$d") $(sqlite3 "$d" 'pragma quick_check' | head -1)"; done; }
newtab() { front 'keystroke "t" using command down'; sleep 3; front "keystroke \"example.com/?$1\""; sleep 1; front 'key code 36'; sleep 8; }
has() { grep -q "example.com/?$2" "$1.json" && echo "  PASS $1 holds $2" || no "$1 lacks $2"; }

if [ "${SIZES:-}" = settings ]; then . "$here/settings.sh"; [ $bad = 0 ] && echo "RESULT PASS" || echo "RESULT FAIL"; exit $bad; fi
quick=0; case "${SIZES:-}" in *quick*) quick=1; SIZES=$(echo "${SIZES/quick/}" | xargs);; esac
for size in ${SIZES:-normal}; do
  echo "=== $size: update"; setup "sync-$size" $size
  launch old; shot $size-old; newtab before-update; quit; see $oldsee $size-1; has $size-1 before-update
  launch new; shot $size-new; quit; [ -d "$f/Library" ] || no "$size: no Library folder"; see show $size-2; whole; same $size-1 $size-2
  launch new; quit; see show $size-3; same $size-2 $size-3
  echo "=== $size: the copy for older versions, owed and rewritten 2 s after a launch"
  for owed in 0 1; do python3 "$here/owe.py" "$f/Library/spaces.sqlite" $owed
    before=$(stat -f %m "$f/session.sqlite"); start new; pid=; for _ in $(seq 100); do pid=$(pidof_ new); [ -n "$pid" ] && break; sleep 0.1; done; sleep 30
    echo "  owed $owed: copy written while running: $([ "$(stat -f %m "$f/session.sqlite")" != "$before" ] && echo yes || echo no)"
    kill -0 "$pid" 2>/dev/null && echo "  still running" || no "$size: Crest ended by itself"; echo "  main process $(sudo footprint "$pid" 2>/dev/null | grep -i 'phys_footprint' | tr -s ' \n' ' ')"
    quit; python3 "$here/owe.py" "$f/Library/spaces.sqlite"; done
  see show $size-3b; whole; see older $size-3c; same $size-3b $size-3c expected
  [ $quick = 1 ] && continue
  echo "=== $size: go back and update again"
  launch new; newtab in-new; quit; see show $size-4; has $size-4 in-new
  see older $size-copy; same $size-4 $size-copy expected
  launch old; shot $size-back; newtab in-old; quit; see $oldsee $size-5; has $size-5 in-old
  launch new; shot $size-again; quit; see show $size-6; whole; has $size-6 in-old; has $size-6 before-update; has $size-6 in-new
  same $size-4 $size-6 expected
  for n in before-update in-new in-old; do has $size-6 $n; done
done
stop=${SIZES:-normal}; stop=${stop##* }
if [ $quick = 0 ]; then
echo "=== forced stops during the move, $stop"
for ms in 0 150 500 1500 4000; do setup "sync-stop" "$stop"; see older stop-before
  start new; for _ in $(seq 1500); do [ -e "$f/Library.partial" ] || [ -d "$f/Library" ] && break; sleep 0.02; done
  sleep "$(awk "BEGIN{print $ms/1000}")"; ls "$f" | tr '\n' ' '; pkill -9 -f "^$w/new/Crest.app/Contents"; sleep 3
  launch new; quit; see show stop-after; whole; same stop-before stop-after; done
echo "=== forced stops in use"
setup sync-use "$stop"; launch new
for i in 1 2 3; do newtab kill$i; sleep 3; pkill -9 -f "^$w/new/Crest.app/Contents"; sleep 3; see show use-$i; whole; for n in $(seq $i); do has use-$i kill$n; done; launch new; shot use-$i; done; quit; see show use-end; for n in 1 2 3; do has use-end kill$n; done
fi
ls "$HOME/Library/Logs/DiagnosticReports" 2>/dev/null | grep -i crest | sed 's/^/CRASH /'
[ $bad = 0 ] && echo "RESULT PASS" || { echo "RESULT FAIL"; exit 1; }
