# Types into a page with made-up libraries of 25, 426 and 1,281 saved tabs, and measures what each key costs.
set -uo pipefail
here="$PWD/.command-cost"; w="$RUNNER_TEMP/w"; mkdir -p "$w"; cd "$w"; sw_vers -productVersion; sysctl -n machdep.cpu.brand_string
if [ -n "${TAG:-}" ]; then
  gh release download "$TAG" --dir dl --pattern 'Installer-*.dmg' || exit 1; mkdir -p mnt; hdiutil attach -nobrowse -readonly -quiet -mountpoint mnt dl/Installer-*.dmg; ditto mnt/Crest.app Crest.app; hdiutil detach -quiet mnt
else ditto -x -k ../CrestChromium.zip .; mv "Crest Check.app" Crest.app; xattr -cr Crest.app; /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$w/Crest.app"; fi
app="$w/Crest.app"; echo "APP $(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")"
for t in ax pointer acts; do swiftc -O -o $t "$here/$t.swift"; done
python3 "$here/server.py" & site=$!
shot() { screencapture -x "$1.png"; sips -Z 1100 -s format jpeg -s formatOptions 50 "$1.png" --out "$1.jpg" >/dev/null; echo "SHOT $1 $(base64 -i "$1.jpg" | tr -d '\n')"; }
front() { osascript -e 'tell application "System Events" to set frontmost of (first process whose unix id is '"$pid"') to true' -e "tell application \"System Events\" to $1"; }
cpu() { ps -o cputime= -p "$pid" | awk -F: '{ print ($1 * 60 + $2) * 1000 }'; }
measure() { # measure <name> <mode> <times>
  for try in 1 2; do sample "$pid" 7 1 -mayDie -file "s-$try.txt" >/dev/null 2>&1 & sm=$!; sleep 0.7; [ "$2" = none ] || ./acts "$2" "$3"; wait $sm; python3 -I "$here/hot.py" "s-$try.txt" "$1" "$3"; sleep 1; done; }
# Each case is a library, an engine and whether eight made-up extensions are installed.
for case in ${CASES:-s25:chromium s25:chromium:few s25:chromium:ext s426:chromium:few}; do
  IFS=: read -r lib engine ext <<< "$case"; more=; [ -n "$ext" ] && more="--load-extension=$(ls -d "$here/$ext"/* | paste -sd, -) --disable-features=DisableLoadExtensionCommandLineSwitch"
  name="t-$lib-$engine$ext"; f="$HOME/Library/Application Support/Crest/ControlPlane/Isolated/$(printf %s "$name" | shasum -a 256 | cut -d' ' -f1)"; mkdir -p "$f"; files=$lib db="$f/Library/device.sqlite"; case "${TAG:-}" in v0.14.0|v0.13*|v0.12*) files=$lib-0.14.0 db="$f/session.sqlite";; esac; tar xJf "$here/$files.txz" -C "$f"
  sqlite3 "$db" "delete from device_engine; insert into device_engine(id, engine) values(0, '$engine')"
  defaults write "com.pauldavis.crest.isolated.$name" crest.onboarding.completed -bool YES
  open -n --env CREST_ISOLATED_SESSION=1 --env "CREST_ISOLATED_PERSISTENCE_ID=$name" --env CREST_USE_IN_MEMORY_CREDENTIALS=1 "$app" --args "--user-data-dir=$w/profile-$name" --no-first-run --use-mock-keychain --crest-control-plane $more -ApplePersistenceIgnoreState YES
  sleep 15; pid=$(pgrep -f "^$app/Contents/MacOS/" | head -1); engine="$engine$ext"; echo "=== $lib $engine (pid $pid)"
  front 'keystroke "t" using command down'; sleep 2; front 'keystroke "127.0.0.1:8123/"'; sleep 1; front 'key code 36'; sleep 6; ./pointer click 900 600; sleep 1
  if [ "$ext" = cycle ]; then . "$here/walk.sh"; continue; fi
  shot "$name-page"
  measure "$name rest" none 1
  measure "$name newtab-and-5-letters" newtab 8
  front 'keystroke "t" using command down'; sleep 1; printf 'example.com/a' | pbcopy; shot "$name-field"
  measure "$name letters" letters 45
  measure "$name paste" paste 25
  front 'key code 53'; sleep 0.5; front 'key code 53'; sleep 1
  front 'keystroke "l" using command down'; sleep 1; front 'keystroke "127.0.0.1:8123/busy"'; sleep 1; front 'key code 36'; sleep 4
  shot "$name-busy"; measure "$name busy-page-second" none 7
  front 'keystroke "q" using command down'; for _ in $(seq 20); do kill -0 "$pid" 2>/dev/null || break; sleep 1; done; kill -9 "$pid" 2>/dev/null; sleep 2
done
kill $site; echo DONE; exit 0
