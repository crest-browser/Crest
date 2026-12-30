# Google's two sign-in libraries: how they decide on FedCM
cd "$RUNNER_TEMP"; curl -s https://accounts.google.com/gsi/client -o gsi.js
curl -s https://apis.google.com/js/api.js -o api.js
url=$(curl -s https://apis.google.com/js/api.js | grep -oE 'https://apis.google.com/_/scs/[^"]*' | head -1); echo "$url"
curl -s "https://apis.google.com/_/scs/abc-static/_/js/k=gapi.lb.en.smUXTMp7CeY.O/m=auth2/rt=j/sv=1/d=1/ed=1/rs=AHpOoo_-UMASGI-dbLvJPxfO6N46l3l46A/cb=gapi.loaded_0?le=scs,fedcm_migration_mod" -o gapi.js
curl -s "https://accounts.google.com/o/oauth2/iframe" -o iframe.html
wc -c gsi.js gapi.js iframe.html
python3 - <<'P'
import re
for f in ("gsi.js","gapi.js"):
    s=open(f,errors="replace").read(); last=-1000
    for m in re.finditer(r"IdentityCredential|IdentityProvider|fedcm|FedCM|credentials\.get",s):
        if m.start()-last<500: continue
        last=m.start(); print("LIB",f,m.start(),s[max(0,last-350):last+650].replace("\n"," "))
P

python3 - <<'P2'
def show(f,key,b,a,n=9):
    s=open(f,errors="replace").read(); i=-1
    for _ in range(n):
        i=s.find(key,i+1)
        if i<0: break
        print("PART",f,key,i,s[max(0,i-b):i+a].replace("\n"," "))
show("gapi.js","Lw=function",1500,2500)
show("gapi.js","_.tv()",700,900)
show("gapi.js","supportBlocked3PCookies",300,500)
show("gapi.js",".le||",100,200)
show("gapi.js","_.Pr=function",400,500)
show("gsi.js","Hw=function",100,1700)
show("gsi.js","Ow=function",100,1700)
show("gsi.js","Hw(",400,500)
print("LOADER"); print(open("api.js",errors="replace").read()[-3500:].replace("\n"," "))
P2
