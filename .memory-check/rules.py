"""rules.py <ContentFilter folder>: a digest of each compiled list, whatever order a rule names its resource types in."""
import hashlib, json, sys
from pathlib import Path
for file in sorted(Path(sys.argv[1]).glob("*/*")):
    if file.suffix == ".json":
        rules = json.loads(file.read_bytes())
        for rule in rules:
            if "resource-type" in rule["trigger"]: rule["trigger"]["resource-type"].sort()
        print("RULES", file.name, len(rules), hashlib.sha256(json.dumps(rules, sort_keys=True).encode()).hexdigest()[:20])
    elif file.suffix == ".dat": print("ENGINE", file.name, file.stat().st_size, hashlib.sha256(file.read_bytes()).hexdigest()[:20])
