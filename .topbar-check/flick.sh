# Does the hiding top bar go away when the pointer comes from above the window and crosses onto the page?
n=$(grep -n '^menu()' "$PWD/.topbar-check/more.sh" | cut -d: -f1)
head -$((n+1)) "$PWD/.topbar-check/more.sh" > "$RUNNER_TEMP/common.sh"; source "$RUNNER_TEMP/common.sh"
layout "Top Bar"; hides above; away; sw_vers -productVersion
top() { screencapture -x -R40,40,1360,220 "$1.png"; sips -s format jpeg -s formatOptions 60 "$1.png" --out "$1.jpg" >/dev/null; echo "SHOT $VERSION-$1 $(base64 -i "$1.jpg" | tr -d '\n')"; }
slow() { for y in $(seq $1 6 $2); do ./pointer move 740 $y; done; }
clear() { ./pointer glide 740 500 740 $((T+3)); sleep 1; ./pointer glide 740 $((T+30)) 740 500; sleep 2; }
T=140; se "set position of window 1 to {40, $T}"; sleep 1; clear; top rest
# Out over the top and back, or onto the top edge and back, at a person's speeds.
for turn in $((T-12)) $((T+2)); do w=over; [ $turn -gt $T ] && w=edge
  for each in 8 60 120 250; do for dwell in 0 40 120 300; do
    ./pointer flick 740 500 $turn $each $dwell; sleep 3; top "$w-$each-$dwell"; clear
  done; done; done
top rest-again
echo "PASS: the script ran to its end"; kill $pid; exit 0
