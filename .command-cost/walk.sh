# Asks the opened menus whether Open Next Extension is available as pages, tabs and windows change.
cat > next.applescript <<'A'
on run argv
  set processID to (item 1 of argv) as integer
  tell application "System Events" to tell (first process whose unix id is processID)
    set frontmost to true
    repeat with barItem in (menu bar items of menu bar 1)
      if exists menu item "Open Next Extension" of menu 1 of barItem then
        click barItem
        delay 0.8
        set answer to enabled of menu item "Open Next Extension" of menu 1 of barItem
        if (item 2 of argv) is "press" and answer then
          click menu item "Open Next Extension" of menu 1 of barItem
        else
          key code 53
        end if
        return (name of barItem) & " " & answer
      end if
    end repeat
    return "no such item"
  end tell
end run
A
ask() { echo "NEXT $1: $(osascript next.applescript "$pid" "${2:-look}" 2>&1)"; sleep 0.7; }
go() { front 'keystroke "l" using command down'; sleep 1; front "keystroke \"127.0.0.1:8123/$1\""; sleep 1; front 'key code 36'; sleep 2.2; }
ask "quiet page, want false"
go on; ask "page the extension is on for, want true"; ask "asked again, want true"
go off; ask "another page, want false"
go later; ask "before the extension turns on, want false"; sleep 4; ask "after it turned on, same address, want true"
go leaves; ask "before the extension turns off, want true"; sleep 4; ask "after it turned off, same address, want false"
go on; front 'keystroke "t" using command down'; sleep 1; front 'keystroke "127.0.0.1:8123/off"'; sleep 1; front 'key code 36'; sleep 3; ask "new tab without it, want false"
front 'keystroke "w" using command down'; sleep 2; ask "back on the first tab, want true"
ask "opens the popup, want true" press; sleep 2; shot "$name-popup"; front 'key code 53'; sleep 1
front 'keystroke "n" using {command down, shift down}'; sleep 4; shot "$name-private"; ask "private window, want false"
front 'keystroke "q" using command down'; for _ in $(seq 20); do kill -0 "$pid" 2>/dev/null || break; sleep 1; done; kill -9 "$pid" 2>/dev/null; sleep 2
