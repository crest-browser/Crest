n=$(grep -n '^menu()' "$PWD/.topbar-check/more.sh" | cut -d: -f1)
# The Mac's own bash 3.2 can't source a process substitution.
head -$((n+1)) "$PWD/.topbar-check/more.sh" > "$RUNNER_TEMP/common.sh"; source "$RUNNER_TEMP/common.sh"
# Splits the page with a second one.
split() { key 'keystroke "t" using command down'; esc; page page.html?two
  osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid)" -e 'repeat with m in menu bar items of menu bar 1' -e 'repeat with i in menu items of menu 1 of m' -e 'if name of i is "Split With Next Tab" then' -e 'click i' -e 'return "split"' -e 'end if' -e 'end repeat' -e 'end repeat' -e 'end tell' 2>&1 | tail -1; sleep 2; }
full() { key 'keystroke "f" using {command down, control down}'; sleep 4; }
echo "FULL SCREEN"; layout "Top Bar"; hides topbar; away; shot window-away
full; read -r W H < <(osascript -e 'tell application "Finder" to get bounds of window of desktop' | awk -F', ' '{print $3, $4}'); X=0; Y=0; echo "screen $W x $H"; se 'get {position, size} of every window'
away; shot full-away; out; shot full-out; film full
echo "PRESS"; for y in 60 80 110; do out; ./pointer glide $((X+700)) $((Y+30)) $((X+700)) $((Y+y)); ./pointer click $((X+700)) $((Y+y)); sleep 0.6; echo "pressed at $y: $(title)"; done; away; shot full-after
X=0; full; X=40; Y=40; W=1360; H=860; away; shot window-again; out; shot window-again-out; away
layout "Tab Strip"; hides tabstrip; full; X=0; Y=0; read -r W H < <(osascript -e 'tell application "Finder" to get bounds of window of desktop' | awk -F', ' '{print $3, $4}'); away; shot full-strip-away; out; shot full-strip-out; away; full
kill $pid; sleep 2; echo "RIGHT TO LEFT"; X=40; Y=40; W=1360; H=860; id=rtl; defaults write "com.pauldavis.crest.isolated.$id" crest.onboarding.completed -bool YES
open() { command open "$@" -AppleTextDirection YES -NSForceRightToLeftWritingDirection YES; }
launch; page page.html; layout "Top Bar"; hides rtl; away; shot rtl-away; out; shot rtl-out; film rtl
echo "PRESS"; for y in 64 80 110; do out; ./pointer glide $((X+700)) $((Y+30)) $((X+700)) $((Y+y)); ./pointer click $((X+700)) $((Y+y)); sleep 0.6; echo "pressed at $y: $(title)"; done; away
split; away; shot rtl-split-away; out; shot rtl-split-out; away
layout "Tab Strip"; hides rtlstrip; away; shot rtl-strip-away; out; shot rtl-strip-out; film rtlstrip
echo "PASS: the script ran to its end"; kill $pid; exit 0
