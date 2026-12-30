start questions; tab ask; shot ask
nth 0; asks alert; esc; asks alert-escape; quiet OK
nth 1; asks confirm; ret; nth 1; esc
nth 2; asks prompt; key 'keystroke "blue"'; ret
nth 3; asks mail; esc; asks mail-escape; quiet Cancel
nth 4; asks place; click "Allow http://127.0.0.1:8810 Location"; sleep 2; asks place-after; quiet "Not Now"
nth 5; asks notes; click "Allow http://127.0.0.1:8810 Notifications"; sleep 2; asks notes-after
nth 6; asks microphone; esc; asks microphone-after
tab files; nth 0; asks risky; esc; asks risky-escape; quiet Cancel
nth 2; asks signin; key 'keystroke "made-up"'; key 'key code 48'; key 'keystroke "words"'; ret; sleep 2; asks signed-in
words() { spot click 65 30; key 'keystroke "ab"'; sleep 1; }
tab leave; words; spot click 65 64; asks leave-same-site; esc; asks leave-escape; quiet "Stay on Page"; spot click 65 86; asks leave-other-site; click "Stay on Page"; asks stayed; spot click 65 86; click "Leave Page"; sleep 2; asks left
tab leave; words; go 127.0.0.1:8810/green; asks leave-by-address; click "Stay on Page"; key 'keystroke "r" using command down'; sleep 3; asks leave-reload; click "Stay on Page"
key 'keystroke "w" using command down'; sleep 3; asks close-tab; click "Stay on Page"; alive
key 'keystroke "q" using command down'; sleep 3; asks quit-unsaved; click "Stay on Page" || esc; alive
tab form; nth 0; sleep 3; key 'keystroke "r" using command down'; sleep 3; asks send-again; esc; asks send-escape; quiet Cancel; key 'keystroke "r" using command down'; sleep 3; click "Send Again" || click "Continue"; sleep 3; asks sent-again
tab files; nth 1; sleep 2; key 'keystroke "q" using command down'; sleep 4; asks quit-downloading; click "Leave Page"; sleep 2; asks quit-downloading-next; esc; asks quit-escape; quiet "Keep Browsing"; alive
tab leave; words; key 'keystroke "w" using {command down, shift down}'; sleep 3; asks close-window; alive; key 'keystroke "n" using command down'; sleep 5; asks reopened; ./ax "$pid" state | grep -E "Window|SELECTED" | sed 's/^/R /' | head
stop
