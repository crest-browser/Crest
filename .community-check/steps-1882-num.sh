# A second Space in the first Private window, then another window: title and Space must both say 3.
eval "$(grep -E '^(screen|sys|windows|private)\(\)' "$here/steps-1882-new.sh")"
launch num; private; windows "one private"; click "space-manager-button"; sleep 4; screen 1-manager
click "space-manager-new-space" || ./ax "$pid" press "New Space"; sleep 4; screen 2-added; ./ax "$pid" dump | grep -E "Private" | head
key 'key code 53'; sleep 2; private; windows "after a second Space"; screen 3-number; ./ax "$pid" dump | grep -oE "Private( [0-9]+)?(\||,|$)" | sort | uniq -c
kill $pid; exit 0
