#!/usr/bin/env python3
"""Compares made-up Crest libraries. Read-only: it works on a temporary copy.

  check.py show <folder>              what the folder's library holds
  check.py older <folder>             what the copy older versions open holds
  check.py same <before.json> <after.json>
  check.py kept <before.json> <after.json>
kept allows what a launch does by itself: old tabs move to closed tabs, new
items appear, visits count up, and one oldest visit leaves for each new one.
show and older print a summary, and write the whole content with --save <file>.
"""
import collections, json, os, shutil, sqlite3, sys, tempfile


def copied(paths):
    folder = tempfile.mkdtemp()
    for path in paths:
        for suffix in ("", "-wal"):
            if os.path.exists(path + suffix):
                shutil.copy(path + suffix, folder)
    return folder


def ident(value):
    return (value["rawValue"] if isinstance(value, dict) else value).upper()


def tab(value):
    return [value.get("customTitle") or value.get("title"), value.get("url")]


def older(folder):
    held = collections.defaultdict(dict)
    copy = copied([os.path.join(folder, "session.sqlite")])
    parts = dict(sqlite3.connect(os.path.join(copy, "session.sqlite")).execute("SELECT part, data FROM checkpoint"))
    for space in json.loads(parts["core"])["spaces"]:
        name = ident(space["id"])
        held["spaces"][name] = space["name"]
        for item in space["tabs"]:
            held["tabs"][name + " " + ident(item["id"])] = tab(item)
        for item in space.get("archivedTabs", []):
            held["closed tabs"][name + " " + ident(item["tab"]["id"])] = tab(item["tab"])
        for item in json.loads(parts.get("history." + name, b"[]")):
            held["visits"][name + " " + ident(item["id"])] = [item["url"], item["visitCount"]]
    shutil.rmtree(copy)
    return held


def library(folder):
    names = ["spaces", "history", "archive"]
    copy = copied([os.path.join(folder, "Library", name + ".sqlite") for name in names])
    rows, owed = {}, []
    for name in names:
        base = sqlite3.connect(os.path.join(copy, name + ".sqlite"))
        entries = list(base.execute("SELECT kind, space, key, place, data FROM library_entry"))
        if name == "spaces":
            owed = list(base.execute("SELECT file, number, kind, space, key, place, data FROM hand_over ORDER BY number, step"))
        taken = max([e[3] for e in entries if "taken" in e[0].lower()] or [0])
        for kind, space, key, _, data in entries + [o[2:] for o in owed if o[0] == name and o[1] > taken]:
            if data is None:
                rows.pop((kind, space, key), None)
            else:
                rows[kind, space, key] = data
        base.close()
    shutil.rmtree(copy)
    held = collections.defaultdict(dict)
    for (kind, space, key), data in rows.items():
        if kind == "space":
            held["spaces"][key.upper()] = json.loads(data)["name"]
        elif kind == "tab":
            held["tabs"][space.upper() + " " + key.upper()] = tab(json.loads(data))
        elif kind in ARCHIVE:
            held["closed tabs"][space.upper() + " " + key.upper()] = tab(json.loads(data)["tab"])
        elif kind in VISIT:
            value = json.loads(data)
            held["visits"][space.upper() + " " + key.upper()] = [value["url"], value["visitCount"]]
    return held


ARCHIVE, VISIT = ("archived_tab",), ("visit", "history")

if __name__ == "__main__":
    command, args = sys.argv[1], sys.argv[2:]
    if command == "same":
        before, after = (json.load(open(path)) for path in args[:2])
        different = 0
        for kind in sorted(set(before) | set(after)):
            a, b = before.get(kind, {}), after.get(kind, {})
            gone, new = set(a) - set(b), set(b) - set(a)
            changed = [key for key in set(a) & set(b) if a[key] != b[key]]
            different += len(gone) + len(new) + len(changed)
            print(f"{kind}: {len(a)} before, {len(b)} after, {len(gone)} gone, {len(new)} new, {len(changed)} changed")
            for label, keys, source in (("gone", gone, a), ("new", new, b), ("changed", changed, b)):
                for key in sorted(keys)[:8]:
                    print(f"   {label}: {source[key]}")
        print("SAME" if not different else "DIFFERENT")
        sys.exit(1 if different else 0)
    if command == "kept":
        before, after = (json.load(open(path)) for path in args[:2])
        faults = []
        def everything(held): return {**held.get("closed tabs", {}), **held.get("tabs", {})}
        a, b = everything(before), everything(after)
        faults += [f"tab lost: {a[k]}" for k in a if k not in b and a[k][1]]
        faults += [f"tab address changed: {a[k]} {b[k]}" for k in a if k in b and a[k][1] != b[k][1]]
        blank = [k for k in a if k not in b and not a[k][1]]
        if before["spaces"] != after["spaces"]: faults.append("spaces differ")
        a, b = before["visits"], after["visits"]
        gone, new = set(a) - set(b), set(b) - set(a)
        if len(gone) > len(new): faults.append(f"{len(gone)} visits gone, {len(new)} new")
        faults += [f"visit changed: {a[k]} {b[k]}" for k in a if k in b and (a[k][0] != b[k][0] or b[k][1] < a[k][1])]
        moved = set(before["tabs"]) & set(after.get("closed tabs", {}))
        print(f"kept: {len(moved)} tabs moved to closed, {len(blank)} blank tabs gone, visits {len(gone)} gone {len(new)} new, {len(faults)} faults")
        for fault in faults[:12]: print("   " + fault)
        sys.exit(1 if faults else 0)
    held = library(args[0]) if command == "show" else older(args[0])
    for kind, items in held.items():
        print(f"{kind}: {len(items)}")
    if "--save" in args:
        json.dump(held, open(args[args.index("--save") + 1], "w"))
