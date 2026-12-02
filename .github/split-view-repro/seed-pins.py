"""Pin the unpacked test extensions in the isolated Chromium profile."""
import json
import pathlib
import sys

user_data, extension_root = map(pathlib.Path, sys.argv[1:])
profiles = sorted(user_data.glob("Crest-*/Secure Preferences"))
if not profiles:
    raise SystemExit("The seed launch created no Crest Space profile.")
for secure in profiles:
    settings = json.loads(secure.read_text())["extensions"]["settings"]
    pins = [
        extension_id
        for extension_id, details in settings.items()
        if pathlib.Path(details["path"]).is_relative_to(extension_root)
    ]
    if not pins:
        raise SystemExit(f"The fixture did not load in {secure.parent.name}.")
    path = secure.with_name("Preferences")
    preferences = json.loads(path.read_text())
    extensions = preferences.setdefault("extensions", {})
    extensions["pinned_extensions"] = pins
    # Chromium disables unpacked extensions while developer mode is off.
    extensions.setdefault("ui", {})["developer_mode"] = True
    path.write_text(json.dumps(preferences))
    print(f"Pinned {len(pins)} fixture actions in {secure.parent.name}.")
