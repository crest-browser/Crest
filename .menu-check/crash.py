import json,sys,collections
t=open(sys.argv[1]).read(); h,b=t.split("\n",1); d=json.loads(b)
print("CRASH",d.get("exception"),d.get("termination",{}).get("indicator"),"faulting",d.get("faultingThread"))
th=d["threads"][d["faultingThread"]]; f=th["frames"]; n=[x.get("symbol","?") for x in f]; print("frames",len(n))
for x in n[:60]: print("  ",x[:120])
print("repeats",[(k[:70],v) for k,v in collections.Counter(n).most_common(12) if v>2])
