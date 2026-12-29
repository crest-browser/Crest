# A window with two Spaces and shared pins, with animations on.
swiftc -o motion "$here/motion.swift"
defaults write com.apple.universalaccess reduceMotion -bool false; sudo -n chown "$(id -un)" "$HOME/Library/Preferences/com.apple.universalaccess.plist" 2>&1; killall cfprefsd; sleep 2; ./motion
spaces() { name=$1; defaults write "com.pauldavis.crest.isolated.pr-$name" crest.onboarding.completed -bool YES
  open -n --env CREST_ISOLATED_SESSION=1 --env CREST_SUBSPACES_SESSION=1 --env CREST_ISOLATED_PERSISTENCE_ID="pr-$name" --env CREST_USE_IN_MEMORY_CREDENTIALS=1 "$app" --args --crest-control-plane "--user-data-dir=$PWD/profile-$name" --no-first-run --no-default-browser-check --use-mock-keychain -ApplePersistenceIgnoreState YES; sleep 20
  pid=$(pgrep -f "$app/Contents/MacOS/" | head -1); se 'set frontmost to true'; se "set position of window 1 to {$X, $Y}"; se "set size of window 1 to {$WW, $HH}"; sleep 2
  win=$(./pointer windows | awk -v p=$pid '$2==p' | grep ' 0 {' | head -1 | awk '{print $1}'); echo "=== $VERSION $name pid $pid window $win"; }
state() { echo "STATE $VERSION $1"; tr -d "\000" < web.log | grep ASK | sort | uniq -c; ./ax "$pid" state | grep -iE "Window|SELECTED|note|reading|Background|FOCUSED" | head -24; shot "$1"; }
