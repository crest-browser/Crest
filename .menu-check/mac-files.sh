# Do the library's own files let go of a cleared visit, in an app that never synced?
set -uo pipefail
here="$PWD/.menu-check"; w="$RUNNER_TEMP/w"; mkdir -p "$w/out"; cd "$w"; ditto -x -k "$RUNNER_TEMP/CrestSmoke.zip" .; app="$w/CrestNativeCore.app"; xattr -cr "$app"
swiftc -o ax "$here/ax.swift"; swiftc -o pointer "$here/pointer.swift"; : > web.log; python3 "$here/server.py" web.log & sleep 1
name=files; f="$HOME/Library/Application Support/Crest/ControlPlane/Isolated/$(printf %s $name | shasum -a 256 | cut -d' ' -f1)"
{
osa() { osascript -e 'tell application "System Events" to tell (first process whose unix id is '"$pid"')' "$@" -e 'end tell' 2>&1; }
key() { osa -e 'set frontmost to true' -e "$1" | grep -v '^$'; }
shot() { screencapture -x "$1.png"; sips -Z 1300 -s format jpeg -s formatOptions 60 "$1.png" --out "out/$1.jpg" >/dev/null; ./ax "$pid" state > "out/$1.txt"; }
plain() { defaults write com.pauldavis.crest.smoke crest.onboarding.completed -bool YES; open -n "$app" --args -ApplePersistenceIgnoreState YES -crest.onboarding.completed YES; sleep "$1"; pid=$(pgrep -f "$app/Contents/MacOS/" | head -1); }
launch() { defaults write "com.pauldavis.crest.isolated.$name" crest.onboarding.completed -bool YES
  open -n --env CREST_ISOLATED_SESSION=1 --env "CREST_ISOLATED_PERSISTENCE_ID=$name" --env CREST_USE_IN_MEMORY_CREDENTIALS=1 "$app" --args -ApplePersistenceIgnoreState YES; sleep "$1"; pid=$(pgrep -f "$app/Contents/MacOS/" | head -1); }
go() { key 'keystroke "l" using command down'; sleep 1; key "keystroke \"127.0.0.1:8123/keep/$1\""; key 'key code 36'; sleep 4; }
click() { p=$(./ax "$pid" find "$1" | tail -1); echo "click $1 at $p"; [ -n "$p" ] && ./pointer click $p; sleep 2; }
disk() { echo "DISK $1: kinds $(sqlite3 "$f/Library/spaces.sqlite" 'select kind, count(*) from library_entry group by kind' | tr '\n' ' ')"; (cd "$f/Library" && ls -l | awk '{print "   ",$5,$9}'; for p in keep/a keep/b keep/c keep/d; do echo "  $p in: $(grep -laF "$p" * 2>/dev/null | tr '\n' ' ')"; done); }
clear() { key 'keystroke "," using command down'; sleep 3; click Privacy; shot "$1-privacy"; space=$(./ax "$pid" dump | grep -oE "settings-space-privacy-[0-9A-Fa-f-]+" | head -1); click "$space"; sleep 1; shot "$1-space"; sleep 2
  ./ax "$pid" press "Clear…"; sleep 2; shot "$1-ask"; ./ax "$pid" dump > "out/$1-ask.dump"; ./ax "$pid" press "Clear"; sleep 1; shot "$1-done"; }
# The plain launch's own library, wherever this build keeps it.
own() { f=$(find "$HOME/Library/Application Support" -name spaces.sqlite -not -path "*/Isolated/*" 2>/dev/null | head -1); f="${f%/Library/spaces.sqlite}"; echo "library: $f"; }
# Makes it a library nobody ever set up for sync.
unsync() { sqlite3 "$f/Library/spaces.sqlite" "delete from library_entry where kind in ('journal','older_copy','record','clock'); pragma wal_checkpoint(truncate);"; rm -f "$f"/session.sqlite*; }
quit() { key 'keystroke "q" using command down'; for _ in $(seq 30); do kill -0 "$pid" 2>/dev/null || return; sleep 1; done; echo "still open"; pkill -9 -f "$app/Contents"; sleep 2; }
launch 16; go a; shot start; go b; sleep 12; disk visited
clear one; sleep 6; disk cleared; shot cleared; quit; disk quit
plain 20; own; disk plain-first; quit; disk plain-closed; unsync; disk plain-unsynced; plain 20; disk plain-start; shot plain-start; go c; go d; sleep 12; disk plain-visited; shot plain-pages
clear two; sleep 6; disk plain-cleared; shot plain
go a; go b; sleep 12; disk visited-again; clear three; pkill -9 -f "$app/Contents"; sleep 2; disk ended-at-once
plain 25; disk launched; shot launched; cat web.log; ls ~/Library/Logs/DiagnosticReports | grep -i crest
} > out/all.log 2>&1
tar czf out.tgz out; openssl rand -hex 32 > k; openssl enc -aes-256-cbc -pbkdf2 -in out.tgz -out out.enc -pass file:k
openssl pkeyutl -encrypt -pubin -inkey "$here/../.app-tests/results.pub" -in k -out key.enc
echo "SEALEDKEY $(base64 < key.enc | tr -d '\n')"; base64 < out.enc | tr -d '\n' | fold -w 4000 | sed 's/^/SEALED /'; echo; echo SEALEDEND; exit 0
