"""seed.py <ContentFilter folder> <lists>: the lists as if downloaded just now, and nothing converted from them."""
import hashlib, json, shutil, sys, time
from pathlib import Path
folder, lists = map(Path, sys.argv[1:])
assert folder.name == "ContentFilter"
folder.mkdir(parents=True, exist_ok=True)
for name in ("rules", "engine", "lists"):
    if (folder / name).exists(): shutil.rmtree(folder / name)
shutil.copytree(lists, folder / "lists")
now = int(time.time()); state = {}
for file in lists.glob("*.txt"):
    state[file.stem] = {"digest": hashlib.sha256(file.read_bytes()).hexdigest(), "updatedAt": now, "dueAt": now + 400000, "refresh": 345600, "failures": 0}
for name in ("resources", "link-tracking"):
    state[name] = {"digest": None, "dueAt": now + 400000, "failures": 1}
(folder / "state.json").write_text(json.dumps({"lists": state}))
