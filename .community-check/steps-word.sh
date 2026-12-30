# A completed word (step 9 of 2241): "nettle" completes to an open page's address, then nothing, Command-L or Command-A, then Return.
grep -q nettle /etc/hosts || echo "127.0.0.1 nettle.localhost" | sudo tee -a /etc/hosts
launch word; swiftc -O -o press "$here/press.swift" || exit 1
se "set position of window 1 to {40, 40}"; se "set size of window 1 to {1360, 860}"; X=40; Y=40; WW=1360; HH=860
: > page.log; python3 "$here/click/server.py" page.log & pages=$!; sleep 1
se "click menu item \"Top Bar\" of menu 1 of menu item \"Layout\" of menu \"View\" of menu bar 1"; sleep 2.5
new() { key 'keystroke "t" using command down'; sleep 1.5; key "keystroke \"$1\""; sleep 0.5; key 'key code 36'; sleep 4; }
title() { se 'get name of first window whose subrole is "AXStandardWindow"'; }
new nettle.localhost:8123/nettle; shot page; echo "  the page: $(title)"
for n in 1 2 3; do for then in none cmd+l cmd+a; do new 127.0.0.1:8123/keys; before="$(title)"
  ./press cmd+l 900 n 90 e 90 t 90 t 90 l 90 e 900; shot "word-$then-$n-typed"; a="$(./ax "$pid" focus)"
  [ $then = none ] || { ./press $then 700; shot "word-$then-$n-again"; }; b="$(./ax "$pid" focus)"
  ./press return; sleep 4; shot "word-$then-$n-return"; after="$(title)"; case "$after" in *Nettle*) r="OPENS THE PAGE" ;; *Keys*) r="STAYS" ;; *) r="SOMETHING ELSE" ;; esac
  echo "  word then $then $n: $r | '$before' to '$after' | typed [$a] then [$b]"; ./press esc 300 cmd+w; sleep 1.5; [ "$n$then" = 1none ] && { echo "  after closing: $(title)"; new nettle.localhost:8123/nettle; }; done; done
kill $pages; ls "$HOME/Library/Logs/DiagnosticReports" 2>/dev/null | grep -i crest; kill $pid; exit 0
