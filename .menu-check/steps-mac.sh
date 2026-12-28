open_menu() { click "Space actions"; }
launch new-tab; state start; open_menu; row "New Tab"; state a; shot new-tab
launch reopen; open_menu; row "Reopen Closed Tab"; state a
launch folder; open_menu; row "New Folder"; state a; shot folder; key 'keystroke "Trips"'; key 'key code 36'; sleep 1; state b
launch collapse; open_menu; row "Collapse All Folders"; state a; open_menu; menu again; shot collapse
launch history; open_menu; row "Show History"; state a; shot history
launch clear-other; open_menu; row "Clear Other Tabs"; state a; open_menu; menu again; shot clear-other
launch clear-all; open_menu; row "Clear All Tabs"; state a; open_menu; menu again; shot clear-all; key 'key code 53'; sleep 1; key 'keystroke "z" using command down'; sleep 1; state undone
launch private; key 'keystroke "n" using {command down, shift down}'; sleep 4; state a; open_menu; menu private; shot private
launch manager; click "Show Spaces"; sleep 2; state a; shot manager; click "Space actions" 1; menu first; shot manager-menu; key 'key code 53'; sleep 1; click "Space actions" 2; menu second; row "New Folder"; state b; shot manager-folder
launch manager-history; click "Show Spaces"; sleep 2; click "Space actions" 2; row "Show History"; state a; shot manager-history
kill "$pid"; sleep 2; defaults read "com.pauldavis.crest.isolated.menu-$name" | cut -c1-300 | head -60
