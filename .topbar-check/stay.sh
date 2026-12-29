# Does the hiding top bar go away by itself after full screen? One picture after each wait.
n=$(grep -n '^menu()' "$PWD/.topbar-check/more.sh" | cut -d: -f1)
head -$((n+1)) "$PWD/.topbar-check/more.sh" > "$RUNNER_TEMP/common.sh"; source "$RUNNER_TEMP/common.sh"
toggle() { key 'keystroke "f" using {command down, control down}'; sleep 4; }
series() { for t in 0.5 0.5 1 2; do sleep $t; shot "$1-$2"; set -- "$1" $(($2+1)); done; }
layout "Top Bar"; hides stay; away
for r in 1 2 3; do
  toggle; ./pointer glide 700 420 700 1; sleep 0.8; ./pointer glide 700 4 700 84; sleep 1; ./pointer glide 700 84 700 500; series "full$r" 1
  toggle; ./pointer glide 740 70 740 460; series "left$r" 1
done
# Leaves full screen while the bar is out.
toggle; ./pointer glide 700 420 700 1; sleep 0.8; ./pointer glide 700 4 700 84; sleep 1; toggle; shot leftout-0; ./pointer glide 740 70 740 460; series leftout 1
echo "PASS: the script ran to its end"; kill $pid; exit 0
