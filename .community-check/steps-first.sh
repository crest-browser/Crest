# The very first click with the address open in a Quick Window and in the main window, in a fresh app each time.
mkdir -p clicks/.click-check; cp "$here"/click/* clicks/.click-check/; : > page.log; python3 clicks/.click-check/server.py page.log & pages=$!; sleep 1
told() { sleep 0.8; tr '\n' ';' < page.log; : > page.log; }
qk() { osascript -e "tell application \"System Events\" to $1"; }
verdict() { got="$(told)"; case "$got" in *"mousedown Write here"*) echo "  ok   $1 | $got" ;; *) echo "  LOST $1 | $got" ;; esac; }
for r in 1 2 3 4 5; do for w in "" exam; do launch "first$r$w"
  se 'click menu item "Top Bar" of menu 1 of menu item "Layout" of menu "View" of menu bar 1' >/dev/null; sleep 2
  qk 'keystroke "t" using command down'; sleep 1.5; qk 'keystroke "127.0.0.1:8123/p4"'; sleep 0.5; qk 'key code 36'; sleep 4; ./ax "$pid" state >/dev/null; sleep 1; b=$(./ax "$pid" find "Write here" | head -1)
  for n in 1 2; do qk 'keystroke "l" using command down'; sleep 1; [ -n "$w" ] && qk "keystroke \"$w\""; sleep 0.8; : > page.log; ./pointer click $b; verdict "main window, start $r, '$w', $n"; done
  open -a "$app" "http://127.0.0.1:8123/p6"; sleep 6; ./ax "$pid" state >/dev/null; sleep 1; q=$(./ax "$pid" find "Write here" | head -1); echo "  Quick Window box at $q, main at $b"; [ $r = 1 ] && { screencapture -x now.png; sips -Z 1200 -s format jpeg -s formatOptions 50 now.png --out now.jpg >/dev/null; echo "SHOT quick-$w $(base64 -i now.jpg | tr -d "\n")"; }
  for n in 1 2 3; do qk 'keystroke "l" using command down'; sleep 1; [ -n "$w" ] && qk "keystroke \"$w\""; sleep 0.8; [ $r$n = 11 ] && screencapture -x "out/first-$w.png"; : > page.log; ./pointer click $q; verdict "Quick Window, start $r, '$w', $n"; done
done; done; kill $pages $pid; exit 0
