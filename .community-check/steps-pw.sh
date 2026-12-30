# Random with Symbols on sites with strict rules: ten real fills on the issue's rules, then a few on each other kind.
fill() { page "$1"; at=$(./ax "$pid" find "New password" | head -1); ./pointer click ${at:-400 420}; sleep 2; [ -n "${3:-}" ] && { shot "$3"; ./ax "$pid" state | grep -iE "random|strong|symbol|letters|draw" | head -8; }
  [ "$2" = random ] && { key 'key code 125'; sleep 0.6; }; [ -n "${3:-}" ] && shot "$3-chosen"; key 'key code 36'; sleep 1.8; [ -n "${3:-}" ] && shot "$3-filled"; key 'keystroke "w" using command down'; sleep 0.8; }
launch pw
for n in 1 2 3 4 5 6 7 8 9 10; do if [ $n = 1 ]; then fill pw1 random 1-issue; else fill pw1 random; fi; done
for n in 2 3 4 5 6 7; do echo "RULES pw$n"; fill pw$n random $n-pw; fill pw$n random; fill pw$n random; done
fill pw1 grouped 8-grouped
grep -E "^SAY pw" web.log | python3 -c '
import sys
for l in sys.stdin:
    _,k,v=l.rstrip("\n").split(" ",2); print("FILLED",k,len(v),"symbols:","".join(c for c in v if not c.isalnum()) or "NONE","|",v)'
kill $pid; ls out; exit 0
