# Does the hiding top bar go away when the pointer comes from above the window and crosses onto the page?
n=$(grep -n '^menu()' "$PWD/.topbar-check/more.sh" | cut -d: -f1)
head -$((n+1)) "$PWD/.topbar-check/more.sh" > "$RUNNER_TEMP/common.sh"; source "$RUNNER_TEMP/common.sh"
layout "Top Bar"; hides above; away; sw_vers -productVersion
top() { screencapture -x -R40,40,1360,220 "$1.png"; sips -s format jpeg -s formatOptions 60 "$1.png" --out "$1.jpg" >/dev/null; echo "SHOT $VERSION-$1 $(base64 -i "$1.jpg" | tr -d '\n')"; }
slow() { for y in $(seq $1 6 $2); do ./pointer move 740 $y; done; }
clear() { ./pointer glide 740 500 740 $((T+3)); sleep 1; ./pointer glide 740 $((T+30)) 740 500; sleep 2; }
for T in 140 40; do
  se "set position of window 1 to {40, $T}"; sleep 1; clear; top "$T-rest"
  for r in 1 2 3; do
    ./pointer move 740 $((T-35)); sleep 1; ./pointer glide 740 $((T-35)) 740 500; sleep 1; top "$T-fast$r-1s"; sleep 4; top "$T-fast$r-5s"
    ./pointer glide 740 500 760 520; sleep 2; top "$T-fast$r-moved"; clear; top "$T-fast$r-cleared"
  done
  ./pointer move 740 $((T-35)); sleep 1; slow $((T-35)) $((T+200)); sleep 2; top "$T-slow"; clear
  # Within the window, from the side, and up out of the window over its top.
  ./pointer move 740 500; ./pointer glide 740 500 740 $((T-35)); sleep 2; top "$T-out-above"; clear
done
echo "PASS: the script ran to its end"; kill $pid; exit 0
