# Does the hiding top bar go away by itself after full screen? One picture after each wait.
n=$(grep -n '^menu()' "$PWD/.topbar-check/more.sh" | cut -d: -f1)
head -$((n+1)) "$PWD/.topbar-check/more.sh" > "$RUNNER_TEMP/common.sh"; source "$RUNNER_TEMP/common.sh"
toggle() { key 'keystroke "f" using {command down, control down}'; sleep 4; }
series() { for t in 0.5 0.5 1 2; do sleep $t; shot "$1-$2"; set -- "$1" $(($2+1)); done; }
layout "Top Bar"; hides stay; away
sw_vers -productVersion
top() { screencapture -x -R40,40,1360,150 "$1.png"; sips -s format jpeg -s formatOptions 60 "$1.png" --out "$1.jpg" >/dev/null; echo "SHOT $VERSION-$1 $(base64 -i "$1.jpg" | tr -d '\n')"; }
# The plain window first: reach the bar and leave it.
./pointer glide 740 460 740 42; sleep 1; ./pointer glide 740 70 740 460; sleep 2; top plain
for r in 1 2 3; do
  # The pointer stays on the page the whole time.
  ./pointer glide 700 520 700 500; toggle; toggle; top "a$r-left"; ./pointer glide 700 500 720 520; sleep 3; top "b$r-moved-on-page"
  # Then it reaches the bar and leaves it, twice.
  for n in 1 2; do ./pointer glide 740 460 740 42; sleep 1; top "c$r-reached$n"; ./pointer glide 740 70 740 460; sleep 3; top "d$r-gone$n"; done
done
# Once more with the green button's place of the pointer: at the top edge as full screen ends.
toggle; ./pointer glide 700 420 700 1; sleep 1; toggle; top e-left-from-top; ./pointer glide 700 60 740 460; sleep 3; top f-gone
echo "PASS: the script ran to its end"; kill $pid; exit 0
