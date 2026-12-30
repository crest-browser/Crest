# Sourced by run.sh: changed shortcuts and settings through an update, in the store and in the menu bar.
swiftc -o ax "$here/ax.swift"
keys() { "$w/ax" "$pid" bar | sed -E 's/^ *\[[^]]*\] *>? *//' | grep -E 'Capture Page|Duplicate Tab|Select Space [0-9]|Reload Page|Go to|Spaces > ' | sort | tee "$1.keys"; }
setup sync-settings normal; launch old; quit
python3 "$here/settings.py" change "$f" || no "could not change the settings"
launch old; echo "KEYS in $OLD"; keys old; shot settings-old; quit; python3 "$here/settings.py" show "$f" s1.json
launch new; echo "KEYS in $NEW"; keys new; shot settings-new; quit; python3 "$here/settings.py" show "$f" s2.json
echo "COMPARE after the update"; python3 "$here/settings.py" same s1.json s2.json || no "settings changed in the update"
launch new; quit; python3 "$here/settings.py" show "$f" s3.json; echo "COMPARE after one more start"; python3 "$here/settings.py" same s2.json s3.json || no "settings changed in a restart"
diff old.keys new.keys && echo "  the menu bar shows the same keys"
