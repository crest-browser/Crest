"""Changed shortcuts and settings of a made-up library, before and after an update.
  settings.py change <folder>  |  settings.py show <folder> <file>  |  settings.py same <a> <b>"""
import json, os, sqlite3, sys, glob, uuid
CHOSEN = ["device_shortcut", "device_shortcut_preference", "device_shortcut_repeat", "device_site_zoom", "device_pages",
          "device_custom_filters", "device_site_permission", "device_appearance", "device_layout", "device_bar", "device_search_catalog",
          "device_link", "device_link_behavior", "device_content_blocking", "device_filter_list", "device_engine", "device_site_engine"]
def store(folder):
    held = []
    for path in glob.glob(folder + "/Library/*.sqlite") or [folder + "/session.sqlite"]:
        base = sqlite3.connect(path)
        if base.execute("SELECT count(*) FROM sqlite_master WHERE name='device_shortcut'").fetchone()[0]: held.append(path)
    assert len(held) == 1, held
    return held[0]
if sys.argv[1] == "change":
    path = store(sys.argv[2]); base = sqlite3.connect(path); print("  settings live in", os.path.basename(path))
    rows = {"capturePage": (None, 0, 0), "duplicateTab": ("j", 0, 7), "selectSpace1": ("1", 0, 3), "selectSpace2": ("2", 0, 3), "selectSpace3": ("3", 0, 3)}
    for name, row in rows.items(): base.execute("INSERT OR REPLACE INTO device_shortcut(command,key,special,modifiers) VALUES(?,?,?,?)", (name, *row))
    base.execute("INSERT OR REPLACE INTO device_shortcut_repeat(command,repeats) VALUES('reloadPage',1)")
    base.execute("INSERT OR REPLACE INTO device_pages(id,default_zoom,background_activity,high_frame_rate) VALUES(0,1.25,'throttle',1)")
    base.execute("INSERT OR REPLACE INTO device_custom_filters(id,text) VALUES(0,'example.org##.made-up')")
    base.execute("INSERT OR REPLACE INTO device_site_zoom(profile,host,factor,position) VALUES(?,'example.net',1.5,0)", (str(uuid.uuid4()).upper(),))
    base.commit()
elif sys.argv[1] == "show":
    base = sqlite3.connect(store(sys.argv[2])); held = {}
    for table in CHOSEN:
        if base.execute("SELECT count(*) FROM sqlite_master WHERE name=?", (table,)).fetchone()[0]:
            held[table] = sorted(json.dumps(list(r), default=repr) for r in base.execute(f"SELECT * FROM {table}"))
    json.dump(held, open(sys.argv[3], "w"))
    print("  " + ", ".join(f"{t[7:]} {len(r)}" for t, r in held.items() if r))
else:
    a, b = (json.load(open(p)) for p in sys.argv[2:4]); bad = 0
    for table in CHOSEN:
        gone, new = [r for r in a.get(table, []) if r not in b.get(table, [])], [r for r in b.get(table, []) if r not in a.get(table, [])]
        for r in gone: print("  GONE", table, r[:400]); bad = 1
        for r in new: print("  NEW ", table, r[:400])
    sys.exit(bad)
