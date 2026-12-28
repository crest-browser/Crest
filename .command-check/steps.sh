seen start; menus start
go t example.com "new tab example.com"
shot page; menus page
go t example.org "new tab example.org"
key "previous tab" 'key code 126 using {command down, option down}'
key "next tab" 'key code 125 using {command down, option down}'
key "previous tab, bracket" 'keystroke "[" using {command down, shift down}'
key "most recent tab" 'key code 48 using control down'
go l example.net "open location example.net"
key back 'keystroke "[" using command down' 4
key forward 'keystroke "]" using command down' 4
key reload 'keystroke "r" using command down' 4
key "reload from origin" 'keystroke "r" using {command down, shift down}' 4
key "zoom in" 'keystroke "=" using command down' 1
key "actual size" 'keystroke "0" using command down' 1
echo x | pbcopy; key "copy link" 'keystroke "c" using {command down, shift down}' 1; clip
echo x | pbcopy; key "copy markdown" 'keystroke "c" using {command down, shift down, option down}' 1; clip
echo x | pbcopy; pick Page "Copy Page Title" 1; clip
pick Page "Clear Cache for This Site" 3
pick Page "Clear Cookies for This Site" 3
key pin 'keystroke "d" using command down'
menus pinned
key unpin 'keystroke "d" using command down'
pick Tabs "Save or Unsave Tab"
pick Tabs "Save or Unsave Tab"
pick Tabs "Duplicate Tab"
key "close tab" 'keystroke "w" using command down'
key "reopen" 'keystroke "t" using {command down, shift down}' 4
key find 'keystroke "f" using command down'
key "type in find" 'keystroke "domain"'
key "find next" 'keystroke "g" using command down'
key escape 'key code 53'
key "toggle sidebar" 'keystroke "s" using command down'
key "toggle sidebar back" 'keystroke "s" using command down'
key history 'keystroke "y" using command down'
key "history away" 'keystroke "y" using command down'
pick Tabs "Split With Next Tab" 3
shot split; menus split
key "focus next card" 'key code 124 using {command down, control down}'
key "move card" 'key code 123 using {command down, shift down}'
key "separate" 'keystroke "u" using {command down, option down}'
key "next space" 'key code 124 using {command down, option down}' 3
key "previous space" 'key code 123 using {command down, option down}' 3
key print 'keystroke "p" using command down' 4
shot print
key "print away" 'key code 53'
key "new tab palette" 'keystroke "t" using command down'
key "type command" 'keystroke "duplicate tab"'
shot palette
key "run it" 'key code 36' 4
key "palette open" 'keystroke "t" using command down'
key "close palette only" 'keystroke "w" using command down'
key "new window" 'keystroke "n" using command down' 4
key "close window" 'keystroke "w" using {command down, shift down}' 3
key "private window" 'keystroke "n" using {command down, shift down}' 4
menus private
key "close private" 'keystroke "w" using {command down, shift down}' 3
pick File "New Quick Window" 4
menus quick
shot quick
key "close quick" 'keystroke "w" using command down' 3
key "clear other tabs" 'keystroke "k" using {command down, shift down}' 3
key "reopen after clearing" 'keystroke "t" using {command down, shift down}' 3
key "close last window" 'keystroke "w" using {command down, shift down}' 3
menus none
pick File "New Quick Window" 4
key "close quick alone" 'keystroke "w" using command down' 3
key "window again" 'keystroke "n" using command down' 4
shot end

go t example.com "relaunch: first tab"
go t example.org "relaunch: second tab"
key "relaunch: quit" 'keystroke "x" using {control down, option down}' 1
front; se 'keystroke "q" using command down'; sleep 5; kill -0 "$pid" 2>/dev/null && { echo "still running after quit"; kill "$pid"; sleep 3; }
launch; seen "relaunched"; shot relaunched
sleep 6; seen "relaunched, later"
key "relaunched: reload" 'keystroke "r" using command down' 4
key "relaunched: previous tab" 'key code 126 using {command down, option down}' 3
key "relaunched: reload that" 'keystroke "r" using command down' 4
key "relaunched: pin" 'keystroke "d" using command down'
shot relaunched-end
