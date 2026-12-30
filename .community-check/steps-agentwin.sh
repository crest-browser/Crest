# A coding agent's page opens a page of its own while no window is open: does Crest put a window up?
wins() { osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid) to get name of every window" 2>&1; }
launch agentwin
key 'keystroke "," using command down'; sleep 4; click settings-agents; sleep 3; ./ax "$pid" switches; sleep 2; ./ax "$pid" switches; sleep 2; key 'keystroke "w" using command down'; sleep 2
python3 "$here/agent-open.py" "$app/Contents/Helpers/crest-browser" "$PWD/out" > agent.log 2>&1 & agent=$!
for i in 1 2 3 4 5 6 7 8; do sleep 3; r="$(./ax "$pid" press Allow; ./ax "$pid" press "Allow Agent")"; [ -n "$r" ] && echo "$r"; [ -e agent-ready ] && break; done
for n in 1 2 3 4 5 6; do [ -z "$(wins)" ] && break; key 'keystroke "w" using {command down, shift down}'; sleep 2; done; echo "SAY windows before the agent works: [$(wins)]"; screencapture -x out/1-none.png
osascript -e 'tell application "Finder" to activate'; sleep 1; touch agent-go
for i in $(seq 1 40); do [ -e agent-opened ] && break; sleep 0.5; done; echo "SAY windows after the agent opened its tab: [$(wins)]"; screencapture -x out/2-opened.png
for i in $(seq 1 60); do [ -e agent-clicked ] && break; sleep 0.5; done; echo "SAY windows after its page opened another: [$(wins)], in front: $(osascript -e 'tell application "System Events" to get name of first process whose frontmost is true')"; screencapture -x out/3-clicked.png
wait $agent; cat agent.log; kill $pid; ls out
