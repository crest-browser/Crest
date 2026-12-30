# Opens a drop-down list, closes it, follows a link, goes back and opens the list again, and says whether Crest
# still runs. TAG may name several versions. Ends green when it could look, whatever it found.
set -uo pipefail
here="$PWD/.click-check"; cd "$RUNNER_TEMP"; sw_vers | tail -2; swiftc -o pointer "$here/pointer.swift"; ./pointer windows | grep -E "screen|may"
python3 "$here/server.py" web.log & server=$!; sleep 1; : > web.log
X=40; Y=40; W=1000; H=860; at="300 550"; link="300 630"
key() { osascript -e "tell application \"System Events\" to $1"; sleep "${2:-0.7}"; }
se() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid)" -e "$1" -e 'end tell' 2>&1 | tail -1; }
shot() { screencapture -x "$1.png"; sips -Z 1000 -s format jpeg -s formatOptions 50 "$1.png" --out "$1.jpg" >/dev/null; echo "SHOT $1 $(base64 -i "$1.jpg" | tr -d '\n')"; }
alive() { kill -0 "$pid" 2>/dev/null; }
told() { sleep 0.4; tr '\n' ';' < web.log; : > web.log; }
launch() { id="lists-${v//./-}-$1"; defaults write "com.pauldavis.crest.isolated.$id" crest.onboarding.completed -bool YES
  open -n --env CREST_ISOLATED_SESSION=1 --env "CREST_ISOLATED_PERSISTENCE_ID=$id" --env CREST_USE_IN_MEMORY_CREDENTIALS=1 "$app" --args -ApplePersistenceIgnoreState YES; sleep 16
  pid=$(pgrep -f "^$app/Contents/MacOS/" | head -1); echo "launched $id $pid"; se 'set frontmost to true'; sleep 1; se "set position of window 1 to {$X, $Y}"; se "set size of window 1 to {$W, $H}"; sleep 1
  key 'keystroke "t" using command down' 1.5; key 'keystroke "127.0.0.1:8123/list1"'; key 'key code 36' 5; first=$(told); echo "  page: $first"; case "$first" in *"list1 shown"*) ;; *) echo "RESULT $v $1: VOID, the page never opened"; shot "$v-$1-void"; return 1;; esac; }
list() { ./pointer click $at; sleep 1; [ -n "${2:-}" ] && shot "$v-$1-$2"; [ "$3" = pick ] && { key 'key code 125' 0.2; key 'key code 125' 0.2; key 'key code 36'; } || key 'key code 53'; }
for t in $TAG; do v=${t#v}; mkdir -p "dl-$v" "app-$v" mnt; gh release download "$t" --dir "dl-$v" --pattern 'Installer-*.dmg' || { echo "RESULT $v: no installer"; continue; }
  hdiutil attach -nobrowse -readonly -quiet -mountpoint mnt "dl-$v"/Installer-*.dmg; ditto mnt/Crest.app "app-$v/Crest.app"; hdiutil detach -quiet mnt; app="$PWD/app-$v/Crest.app"
  echo "APP $(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist") build $(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$app/Contents/Info.plist")"
  /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$app"
  for how in escape pick; do launch $how || { kill "$pid"; sleep 4; continue; }
    for n in 1 2 3; do pic=""; [ $n = 1 ] && pic=1; list "$how" "${pic:+first}" $how; echo "  $v $how $n: list closed | $(told)"
      ./pointer click $link; sleep 2; echo "  $v $how $n: followed the link | $(told)"; key 'keystroke "[" using command down' 2; echo "  $v $how $n: went back | $(told)"
      list "$how" "${pic:+again}" $how; sleep 1; if alive; then echo "RESULT $v $how $n: still runs | $(told)"; else echo "RESULT $v $how $n: CREST ENDED | $(told)"; break; fi; done
    alive && { kill "$pid"; sleep 4; alive && kill -9 "$pid"; sleep 1; }; done; done
kill $server; sleep 5; for f in "$HOME"/Library/Logs/DiagnosticReports/*rest*; do [ -f "$f" ] && { echo "CRASH $f"; head -c 6000 "$f"; echo; }; done; exit 0
