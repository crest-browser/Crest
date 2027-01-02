"""make.py FIXTURE OUT SPACES: a made-up library as 0.14.0 and older kept it, 5,000 visits a Space."""
import json, sqlite3, sys, time, uuid
fixture, out, spaces = sys.argv[1], sys.argv[2], int(sys.argv[3])
s = json.load(open(fixture)); now = time.time() - 978307200; new = lambda: str(uuid.uuid4()).upper()
template = s["spaces"][0]; made = []; c = sqlite3.connect(out)
c.execute("CREATE TABLE checkpoint (part TEXT PRIMARY KEY, data BLOB NOT NULL)")
def tab(k, n, i): return {"id": {"rawValue": new()}, "title": f"{k} page {i} with a title of usual length", "url": f"https://site{i%97}.example.com/{k}/{n}/{i}/an-article-with-a-long-address", "placement": "current", "lastActivatedAt": now - i*60, "positionModifiedAt": now - i*60}
for n in range(spaces):
    sp = json.loads(json.dumps(template)); sp.pop("selectedTabID", None); sp.pop("history", None)
    sp.update(id={"rawValue": new()}, profile={"id": new()}, name=f"Space {n+1}", folders=[], splitGroups=[], accessPolicy="open",
        tabs=[tab("tab", n, i) for i in range(40)], archivedTabs=[{"tab": tab("closed", n, i), "archivedAt": now - i*600, "reason": "closed"} for i in range(200)])
    made.append(sp)
    h = [{"id": new(), "url": f"https://site{i%397}.example.com/visit/{n}/{i}/an-article-with-a-long-address?page={i}", "title": f"Visited page {i} with a title of usual length", "firstVisitedAt": now - i*300 - 50, "lastVisitedAt": now - i*300, "visitCount": 1 + i % 4} for i in range(5000)]
    c.execute("INSERT INTO checkpoint VALUES (?,?)", ("history." + sp["id"]["rawValue"], json.dumps(h).encode()))
s["spaces"] = made; s["spaceDeletions"] = []; s.pop("disposableSeedMarker", None); s["defaultSpaceID"] = made[0]["id"]
c.execute("INSERT INTO checkpoint VALUES (?,?)", ("core", json.dumps(s).encode())); c.execute("PRAGMA user_version=1"); c.commit()
