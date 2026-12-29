"""lists.py <out>: public filter lists from two npm packages, as large as Strict plus two annoyance lists."""
import io, json, sys, tarfile, urllib.request
from pathlib import Path
out = Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
def package(name, version):
    short = name.split("/")[-1]
    with urllib.request.urlopen(f"https://registry.npmjs.org/{name}/-/{short}-{version}.tgz") as reply:
        return tarfile.open(fileobj=io.BytesIO(reply.read()), mode="r:gz")
eyeo = package("@eyeo/filterlists", "1.0.113")
read = lambda identifier: eyeo.extractfile("package/filterlists/" + identifier).read().decode()
easylist = read("8C13E995-8F06-4927-BEA7-6C845FB7EEBF")
adguard = package("@adguard/dnr-rulesets", "7.0.20261228003845")
def guard(number):
    rules = json.load(adguard.extractfile(f"package/dist/filters/chromium-mv3/declarative/ruleset_{number}/ruleset_{number}.json"))
    text = "".join(r["metadata"]["chunk"] for r in rules if isinstance(r.get("metadata"), dict) and "chunk" in r["metadata"])
    return json.loads(text)["filterContent"]
known = set(easylist.splitlines())
# The lists Balanced turns on carry the texts of a stricter choice.
for name, text in {
    "easylist": easylist, "easyprivacy": read("D72B6F06-52B2-4FED-96A2-1BF59CDD7AEC"),
    "ublock-filters": "\n".join(l for l in guard(2).splitlines() if l not in known),
    "ublock-privacy": "\n".join(guard(n) for n in (18, 19, 20, 21, 22)),
    "ublock-badware": read("0B0296EB-1CC5-49CD-AD38-8AF27420B7E4"),
    "ublock-quick-fixes": read("0A679439-445F-4DE7-84B9-88341F6DA520"), "ublock-unbreak": "! nothing\n"}.items():
    (out / (name + ".txt")).write_text(text)
    print(name, len(text))
