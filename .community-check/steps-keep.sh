# A completed address stays when everything is selected: twelve steps, five times each, with the address in $PLACE (top, sidebar, icons or quick).
grep -q nettle /etc/hosts || echo "127.0.0.1 nettle.localhost" | sudo tee -a /etc/hosts
launch keep; swiftc -O -o press "$here/press.swift" || exit 1
se "set position of window 1 to {40, 40}"; se "set size of window 1 to {1360, 860}"; X=40; Y=40; WW=1360; HH=860
: > page.log; python3 "$here/click/server.py" page.log & pages=$!; sleep 1; good=0; bad=0
case "$PLACE" in sidebar) preset="Sidebar" ;; icons) preset="Icons" ;; *) preset="Top Bar" ;; esac
se "click menu item \"$preset\" of menu 1 of menu item \"Layout\" of menu \"View\" of menu bar 1"; sleep 2.5
new() { key 'keystroke "t" using command down'; sleep 1.2; key "keystroke \"$1\""; sleep 0.4; key 'key code 36'; sleep 3; }
title() { se 'get name of window 1'; }
nettle() { ./press cmd+l 900 n 90 e 90 t 90 t 90 l 90 e 900; }
focus() { ./ax "$pid" focus; }
text() { focus | cut -d'|' -f3; }
picked() { focus | cut -d'|' -f4; }
begin() { if [ "$PLACE" = quick ]; then open -a "$app" "http://127.0.0.1:8123/keys"; sleep 4; else new 127.0.0.1:8123/keys; fi; case "$(title)" in *Keys*) ;; *) echo "  NOT READY $(title)" ;; esac; : > page.log; }
finish() { ./press esc 300 esc 300; t="$(title)"; ./press cmd+w; sleep 1; [ "$PLACE" != quick ] && case "$t" in *Nettle*) new nettle.localhost:8123/nettle ;; esac; }
say() { [ "$n" = 1 ] && shot "$1"; if [ "$2" = yes ]; then good=$((good+1)); echo "  ok   $PLACE $1 $n | $3"; else [ "$2" = no ] && { bad=$((bad+1)); shot "wrong-$1-$n"; echo "  WRONG $PLACE $1 $n | $3"; } || echo "  SEEN $PLACE $1 $n | $3"; fi; }
opens() { b="$(focus | cut -d'|' -f3,4)"; [ "$n" = 1 ] && shot "$1-selected"; ./press return; sleep 3.5; t="$(title)"; case "$t" in *Nettle*) say $1 yes "field and selection [$b], then '$t'" ;; *) say $1 no "field and selection [$b], then '$t'" ;; esac; }
new nettle.localhost:8123/nettle; echo "the page: $(title)"
for n in 1 2 3 4 5; do
  begin; nettle; ./press cmd+a 500; opens 1; finish
  begin; nettle; ./press cmd+l 500; opens 2; finish
  begin; nettle; ./press cmd+a 500 q 500; [ "$(text)" = q ] && r=yes || r=no; say 3 $r "field '$(text)'"; finish
  begin; nettle; printf none | pbcopy; ./press cmd+a 500 cmd+c 500; c="$(pbpaste)"; case "$c" in *nettle.localhost*) r=yes ;; *) r=no ;; esac; say 4 $r "clipboard '$c' field '$(text)'"; finish
  begin; nettle; ./press delete 700; a="$(text)"; ./press cmd+a 500; b="$(picked)"; ./press return; sleep 3.5; t="$(title)"; case "$t" in *Search*|*oogle*) r=yes ;; *) r=no ;; esac; say 5 $r "after Delete '$a', selected '$b', then '$t'"; finish
  begin; ./press cmd+l 900 z 90 e 90 b 90 z 90 e 90 b 900 cmd+a 500; [ "$(text)|$(picked)" = "zebzeb|zebzeb" ] && r=yes || r=no; say 6 $r "field '$(text)' selected '$(picked)'"; finish
  begin; nettle; ./press cmd+a 500 cmd+z 400; a="$(text)|$(picked)"; ./press cmd+z 400; b="$(text)|$(picked)"; ./press x 500; kill -0 $pid && r=seen || r=no; say 7 $r "after one undo [$a], two [$b], then x '$(text)'"; finish
  begin; nettle; ./press cmd+a 400 cmd+a 400 left 400; a="$(picked)"; ./press x 500; case "$(text)" in x*nettle.localhost*) r=yes ;; *) r=no ;; esac; say 8 $r "selected after Left '$a', then x '$(text)'"; finish
  begin; nettle; ./press shift+cmd+left 500; opens 9; finish
  begin; nettle; se 'click menu item "Select All" of menu 1 of menu bar item "Edit" of menu bar 1' > /dev/null; sleep 0.6; opens 10; finish
  begin; nettle; set -- $(./ax "$pid" focusat); ./pointer triple $(echo "$1 + 20" | bc) $2; sleep 0.8; say 11 seen "field '$(text)' selected '$(picked)'"; finish
  begin; printf none | pbcopy; ./press cmd+l 900 cmd+a 500 cmd+c 500; c="$(pbpaste)"; case "$c" in *127.0.0.1:8123/keys) r=yes ;; *) r=no ;; esac; say 12 $r "clipboard '$c'"; finish
done
echo "ENDED $PLACE: $good right, $bad wrong"; kill $pages; ls "$HOME/Library/Logs/DiagnosticReports" 2>/dev/null | grep -i crest; kill $pid; exit 0
