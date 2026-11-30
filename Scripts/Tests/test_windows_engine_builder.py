"""Protect that the Windows engine builder takes an earlier host back out to the pinned source."""
import hashlib
import importlib.util
import json
from pathlib import Path
import shutil
import sys
import tempfile
import unittest

CONTROL_PLANE = Path(__file__).resolve().parents[1] / "control-plane"
sys.path.insert(0, str(CONTROL_PLANE))
spec = importlib.util.spec_from_file_location("windows_engine_builder", CONTROL_PLANE / "windows-engine-builder.py")
builder = importlib.util.module_from_spec(spec)
spec.loader.exec_module(builder)
ENGINE = builder.chromium_engine.ENGINE
LAYERS = builder.chromium_engine.LAYERS


def section(name: str, old: str, new: str) -> str:
    return f"--- a/{name}\n+++ b/{name}\n@@ -1 +1 @@\n-{old}\n+{new}\n"


def digest(text: str) -> str:
    return hashlib.sha256(text.encode()).hexdigest()


class RemoveHostTests(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        root = Path(self.directory.name)
        self.repo, self.source = root / "earlier", root / "src"
        # The earlier commit's scripts read its own inputs.
        for script in ("chromium_engine.py", "chromium_host.py"):
            target = self.repo / "Scripts/control-plane" / script
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(CONTROL_PLANE / script, target)
        self.write(self.repo, f"{ENGINE}/Patches/series", "shared.patch\n")
        self.write(self.repo, f"{ENGINE}/Patches/shared.patch", section("chrome/BUILD.gn", "a", "b"))
        self.write(self.repo, f"{ENGINE}/host-inputs.json",
                   json.dumps({"chrome/BUILD.gn": {"before": digest("a\n"), "after": digest("b\n")}}))
        self.write(self.repo, f"{ENGINE}/Hosts/win-x64.json", json.dumps({"layers": ["Desktop"]}))
        layer = f"{LAYERS}/Desktop"
        self.write(self.repo, f"{layer}/Patches/series", "desktop-host.patch\n")
        self.write(self.repo, f"{layer}/Patches/desktop-host.patch",
                   section("chrome/BUILD.gn", "b", "c") + section("chrome/app/chrome_exe.rc", "x", "y"))
        self.write(self.repo, f"{layer}/host-inputs.json", json.dumps({
            "chrome/BUILD.gn": {"before": digest("b\n"), "after": digest("c\n")},
            "chrome/app/chrome_exe.rc": {"before": digest("x\n"), "after": digest("y\n")},
        }))

    def tearDown(self):
        self.directory.cleanup()

    @staticmethod
    def write(root: Path, name: str, text: str):
        path = root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8", newline="\n")

    def read(self, name: str) -> str:
        return (self.source / name).read_text(encoding="utf-8")

    def test_an_installed_host_comes_out_through_every_layer(self):
        self.write(self.source, "chrome/BUILD.gn", "c\n")
        self.write(self.source, "chrome/app/chrome_exe.rc", "y\n")
        self.assertEqual(builder.remove_host(self.repo, self.source), 2)
        self.assertEqual(self.read("chrome/BUILD.gn"), "a\n")
        self.assertEqual(self.read("chrome/app/chrome_exe.rc"), "x\n")

    def test_a_file_the_host_never_reached_is_left_alone(self):
        # An apply interrupted before this file leaves it pinned; it must stay so.
        self.write(self.source, "chrome/BUILD.gn", "c\n")
        self.write(self.source, "chrome/app/chrome_exe.rc", "x\n")
        self.assertEqual(builder.remove_host(self.repo, self.source), 1)
        self.assertEqual(self.read("chrome/app/chrome_exe.rc"), "x\n")


if __name__ == "__main__":
    unittest.main()
