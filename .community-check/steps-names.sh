# Names with a dot (2287) and search shortcuts without words (2286): what Return opens.
wins() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get name of every window" 2>&1; }
rows() { ./ax "$pid" dump | grep -iE "palette" | cut -c1-170 | sort -u | head -${1:-14}; }
try() { # try <picture> <text>: types it, looks at the list, presses Return and looks at the page
  key 'key code 53'; sleep 0.5; key 'keystroke "t" using command down'; sleep 2; key "keystroke \"$2\""; sleep 2; shot "$1-typed"; echo "TRY $VERSION [$2]"; rows
  key 'key code 36'; sleep 7; shot "$1-after"; ./ax "$pid" state > /dev/null; sleep 1
  echo "  AFTER windows: $(wins) | address: $(./ax "$pid" dump | grep -iE "address|omnibox" | cut -c1-200 | sort -u | head -3 | tr '\n' ';') | page: $(./ax "$pid" state | grep -oE "router page, signed in|red page|green page|refused|can.t be reached|can.t (open|connect)[^|]{0,40}|ERR_[A-Z_]+|DuckDuckGo" | sort | uniq -c | tr -s ' \n' ' ')"; }
shot() { screencapture -x -o -l "$win" "out/$1.png"; } # the window alone, without the Mac's own questions beside it

short() { key 'key code 53'; sleep 0.5; key 'keystroke "t" using command down'; sleep 2; key "keystroke \"$2\""; sleep 1.5; key 'key code 48'; sleep 1.5; shot "$1-typed"; echo "SHORTCUT $VERSION [$2]"; rows; key 'key code 36'; sleep 8; shot "$1-after"; echo "  AFTER windows: $(wins) | address: $(./ax "$pid" dump | grep -iE "address|omnibox" | cut -c1-200 | sort -u | head -3 | tr '\n' ';')"; }
launch names
try 01-glm 'GLM-5.2'
try 02-python 'python3.12'
try 03-csharp 'c#.net'
try 04-wiki 'wiki/page.html'
try 05-plain 'example.com'
try 06-path 'example.com/v1.2'
short 11-maps gm
short 12-images gi
short 13-google g
echo "ENDED still running: $(ps -o pid= -p "$pid")"; kill $pid; ls out | wc -l; exit 0
