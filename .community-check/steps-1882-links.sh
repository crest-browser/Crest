windows() { echo "WINDOWS $VERSION $1"; osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get name of every window" 2>&1; }
visit() { key 'keystroke "l" using command down'; sleep 1; key "keystroke \"127.0.0.1:8810/$1\""; sleep 0.5; key 'key code 36'; sleep 6; ./ax "$pid" state > /dev/null; }
launch private; visit green; windows start; se "set position of window 1 to {60, 60}"; sleep 1
for i in 1 2 3; do
  osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to perform action \"AXRaise\" of (first window whose name is \"green\")" 2>&1; sleep 1
  p=$(./ax "$pid" find "peek link" | head -1); echo "link $p"; ./pointer right $p; sleep 1.5; [ $i = 1 ] && screencapture -x out/7-link-menu.png
  q=$(./ax "$pid" item "Open in Private Window" | head -1); [ -n "$q" ] || q=$(./ax "$pid" item "Open Link in Private Window" | head -1); echo "item $q"; [ -n "$q" ] || ./ax "$pid" menu | head -30; ./pointer click $q; sleep 5; windows "after link $i"
done
screencapture -x out/8-three-links.png; kill $pid; exit 0
