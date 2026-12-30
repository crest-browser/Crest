# A coding agent reads and clicks a page that groups things in wrappers without a box.
launch agents
key 'keystroke "," using command down'; sleep 4; click settings-agents; sleep 3; screencapture -x out/s1.png
./ax "$pid" switches; sleep 2; ./ax "$pid" switches; sleep 2; screencapture -x out/s2.png; key 'keystroke "w" using command down'; sleep 2
helper="$app/Contents/Helpers/crest-browser"; ls -la "$helper"; ls ~/Library/Application\ Support/Crest/Agents
python3 "$here/agent.py" "$helper" "$PWD/out" > agent.log 2>&1 & agent=$!
for i in 1 2 3 4 5 6; do sleep 4; r="$(./ax "$pid" press Allow; ./ax "$pid" press "Allow Agent")"; [ -n "$r" ] && { echo "$r"; break; }; [ $i = 2 ] && { screencapture -x out/s3.png; ./ax "$pid" state | tail -20; }; done
wait $agent; cat agent.log; grep SAY web.log; screencapture -x out/s9.png; kill $pid; ls out
