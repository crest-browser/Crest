# A copied file has a new time: has the library know its copy by it, as it did where the library was made.
import json, os, sqlite3, sys
home = sys.argv[1]; file = os.stat(home + "/session.sqlite")
db = sqlite3.connect(home + "/Library/spaces.sqlite"); stamp = json.loads(db.execute("select data from library_entry where kind='older_copy'").fetchone()[0])
stamp["length"], stamp["modifiedAt"] = file.st_size, 621355968000000000 + file.st_mtime_ns // 100
db.execute("update library_entry set data=? where kind='older_copy'", (json.dumps(stamp, separators=(",", ":")).encode(),)); db.commit(); db.close()
