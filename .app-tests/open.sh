set -euo pipefail
# Applies the change to test, which only its dispatcher's key opens.
key=$(python3 -c 'import json,os;print(json.load(open(os.environ["GITHUB_EVENT_PATH"]))["inputs"].get("key") or "")')
[ -n "$key" ] || { echo "no key"; exit 1; }
echo "::add-mask::$key"
printf %s "$key" > "$RUNNER_TEMP/change.key"
openssl enc -d -aes-256-cbc -pbkdf2 -in .app-tests/change.enc -out "$RUNNER_TEMP/change.patch" -pass "file:$RUNNER_TEMP/change.key"
git apply --whitespace=nowarn "$RUNNER_TEMP/change.patch"
rm "$RUNNER_TEMP/change.key" "$RUNNER_TEMP/change.patch"
echo "change applied"
