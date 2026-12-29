# Shows whether the copy older versions open is owed a refresh, or sets it.
import json, sqlite3, sys
base = sqlite3.connect(sys.argv[1])
rows = [r for r in base.execute("SELECT rowid, kind, data FROM library_entry") if "copy" in r[1].lower()]
assert len(rows) == 1, [r[1] for r in rows]
row, kind, data = rows[0]
value = json.loads(data)
if len(sys.argv) > 2:
    value["owed"] = sys.argv[2] == "1"
    text = json.dumps(value, separators=(",", ":"))
    base.execute("UPDATE library_entry SET data = ? WHERE rowid = ?", (text.encode() if isinstance(data, bytes) else text, row))
    base.commit()
print("  stamp owed", value["owed"], "at", value["at"])
