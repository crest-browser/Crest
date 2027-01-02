# library.py make <dir> | dump <dir>: fills a made-up library, or prints what it keeps, without what changes by itself.
import sqlite3, json, sys, uuid, copy
do, d = sys.argv[1:3]; L = d + "/Library/"
js = lambda x: json.dumps(x, separators=(",", ":"), sort_keys=True)
up = lambda: str(uuid.uuid4()).upper()
if do == "make":
    c = sqlite3.connect(L + "spaces.sqlite"); rows = c.execute("select key, place, uploads, data from library_entry where kind='space'").fetchall()
    key, place, uploads, data = rows[0]; first = json.loads(data); first["name"] = "Home"; second = copy.deepcopy(first)
    second["id"] = {"rawValue": up()}; second["profile"]["id"] = up(); second["name"] = "Work"; second["symbol"] = "briefcase"
    c.execute("update library_entry set data=? where kind='space' and key=?", (js(first).encode(), key))
    put = lambda kind, space, k, p, x: c.execute("insert into library_entry(kind, space, key, place, uploads, data) values(?,?,?,?,?,?)", (kind, space, k, p, uploads, js(x).encode()))
    put("space", "", second["id"]["rawValue"], place + 1048576, second)
    for s, pin, folder, saved in ((first, "Pin home", "Reading", ["Saved one", "Saved two"]), (second, "Pin work", "Projects", ["Plan one"])):
        sid = s["id"]["rawValue"]; f = up(); n = 1
        put("folder", sid, f, 1048576, {"id": {"rawValue": f}, "location": "saved", "title": folder, "symbol": "book", "color": {"red": .7, "green": .2, "blue": .1, "alpha": 1}, "isCollapsed": False})
        for title, where in [(pin, "pinned")] + [(t, "saved") for t in saved]:
            u = "http://127.0.0.1:8123/" + title.replace(" ", "").lower() + "/1"; t = up(); n += 1
            x = {"id": {"rawValue": t}, "title": title, "url": u, "savedURL": u, "symbol": "globe", "placement": where, "lastActivatedAt": 800000000.25, "positionModifiedAt": 799999999.125, "titleModifiedAt": 799999998.75, "keepsPageLoaded": False}
            if where == "saved": x["folderID"] = {"rawValue": f}
            put("tab", sid, t, n * 1024, x)
    k, data = c.execute("select key, data from library_entry where kind='session'").fetchone(); s = json.loads(data); print("session had", list(s))
    s.setdefault("appPreferences", {}).update({"newTabPosition": "bottom", "newTabsJoinFolder": True, "hidesNowPlaying": True, "opensReleaseNotesAfterUpdate": False, "pinnedTabsAfterClosing": "returnToSavedURL", "offersTranslation": False})
    c.execute("update library_entry set data=? where kind='session'", (js(s).encode(),)); c.commit(); c.close()
    c = sqlite3.connect(L + "device.sqlite")
    c.execute("insert or replace into device_shortcut(command, key, special, modifiers) values('reloadFromOrigin','y',0,3)"); c.execute("insert or replace into device_shortcut(command, key, special, modifiers) values('stopLoading',null,0,0)")
    c.execute("delete from device_pages"); c.execute("insert into device_pages(id, default_zoom, background_activity, high_frame_rate) values(0,1.25,'suspend',1)")
    c.execute("delete from device_content_blocking"); c.execute("insert into device_content_blocking(id, level) values(0,'strict')")
    c.commit(); c.close()
else:
    c = sqlite3.connect("file:" + L + "spaces.sqlite?mode=ro", uri=True); names = {}
    for kind in ("space", "folder", "tab", "session"):
        for space, k, p, data in c.execute("select space, key, place, data from library_entry where kind=? order by space, place", (kind,)):
            x = json.loads(data)
            if kind == "space": names[k] = x["name"]; x = {q: x.get(q) for q in ("id", "profile", "name", "symbol", "accent", "branding", "browsingPreferences", "credentialPreferences", "accessPolicy", "isSavedTabsExpanded")}
            if kind == "tab":
                if x["placement"] not in ("pinned", "saved"): print("open tab |", names.get(space), "|", x["title"], "|", x["url"]); continue
                x = {q: x.get(q) for q in ("id", "title", "url", "savedURL", "placement", "folderID")}
            if kind == "session": x = x.get("appPreferences")
            print(kind, "|", names.get(space, ""), "|", js(x))
    c = sqlite3.connect("file:" + L + "device.sqlite?mode=ro", uri=True)
    for t in ("device_shortcut", "device_shortcut_preference", "device_shortcut_repeat", "device_pages", "device_content_blocking", "device_filter_list", "device_engine", "device_appearance", "device_layout", "device_bar", "device_link", "device_link_behavior"):
        try: print(t, "|", sorted(map(str, c.execute("select * from " + t).fetchall())))
        except Exception as e: print(t, "| NOT THERE", e)
