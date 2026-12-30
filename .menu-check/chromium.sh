set -uo pipefail
here="$PWD/.menu-check"; cd "$RUNNER_TEMP"; mkdir -p smoke; ditto -x -k CrestChromium.zip smoke; app="$PWD/smoke/Crest Check.app"; xattr -cr "$app"
sed -n '/^swiftc/p;/^state()/p;/^menu()/p;/^row()/p;/^shot()/p;/^click()/p;/^key()/p' "$here/mac.sh" > lib.sh; . ./lib.sh
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$app"
launch() { name=$1; [ -n "${pid:-}" ] && { kill "$pid"; sleep 4; }; defaults write "com.pauldavis.crest.isolated.menu-$name" crest.onboarding.completed -bool YES
  open -n --env CREST_ISOLATED_SESSION=1 --env CREST_ISOLATED_PERSISTENCE_ID="menu-$name" --env CREST_USE_IN_MEMORY_CREDENTIALS=1 --env CREST_SHOWCASE_SESSION=1 "$app" --args --crest-control-plane "--user-data-dir=$PWD/profile-$name" --no-first-run --no-default-browser-check --use-mock-keychain ${flags:-} -ApplePersistenceIgnoreState YES; sleep 20
  pid=$(pgrep -f "$app/Contents/MacOS/" | head -1); echo "=== $VERSION chromium $name (pid $pid)"; }
rclick() { at=$(./ax "$pid" find "$1" | sed -n "${2:-1}p"); [ -z "$at" ] && { echo "MISSING $1"; return; }; ./pointer right $at; sleep 2; }
page() { key 'keystroke "t" using command down'; sleep 2; key "keystroke \"$1\""; key 'key code 36'; sleep ${2:-8}; ./ax "$pid" state >/dev/null; sleep 2; }
python3 "$here/site.py" & site=$!; sleep 1
. "$here/steps-chromium.sh"
kill $site
exit 0
