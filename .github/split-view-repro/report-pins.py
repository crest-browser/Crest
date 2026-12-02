"""Report each Chromium profile's fixture pins, for the Split View harness log."""
import json
import pathlib
import sys

user_data, extension_root = map(pathlib.Path, sys.argv[1:])
for profile in sorted(user_data.glob("Crest-*")):
    preferences = json.loads((profile / "Preferences").read_text()) if (profile / "Preferences").exists() else {}
    secure_path = profile / "Secure Preferences"
    secure = json.loads(secure_path.read_text()) if secure_path.exists() else {}
    settings = secure.get("extensions", {}).get("settings", {})
    loaded = [
        (extension_id, details.get("disable_reasons"), details.get("location"), details.get("creation_flags"))
        for extension_id, details in settings.items()
        if pathlib.Path(details.get("path", "/")).is_relative_to(extension_root)
    ]
    pinned = preferences.get("extensions", {}).get("pinned_extensions")
    reset = preferences.get("prefs", {}).get("tracked_preferences_reset")
    developer = preferences.get("extensions", {}).get("ui", {}).get("developer_mode")
    print(f"{profile.name}: loaded {loaded} pinned {pinned} developer {developer} reset {reset}")
