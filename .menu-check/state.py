import re, sys
seen = None
for l in open(sys.argv[1]):
    m = re.match(r"\s*(?:→)?\s*(Button|StaticText|TextField|SecureTextField|NavigationBar|Alert|Sheet|Switch|Cell|SearchField), ", l)
    if not m: continue
    n = re.search(r"label: '([^']*)'", l); v = re.search(r"value: (.*)$", l); i = re.search(r"identifier: '([^']*)'", l)
    t = f"   {m[1]} {n[1] if n else ''} {'= ' + v[1].strip()[:50] if v else ''} {'Selected' if 'Selected' in l else ''}{' Focused' if 'Focus' in l else ''}{' Disabled' if 'Disabled' in l else ''}"
    if (n or i) and t != seen: print(t[:140]); seen = t
