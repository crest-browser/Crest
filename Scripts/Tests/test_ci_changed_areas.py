"""Protect the routing of app builds and rolling releases."""
import importlib.util
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


SCRIPT = Path(__file__).resolve().parents[1] / "ci-changed-areas.py"
spec = importlib.util.spec_from_file_location("ci_changed_areas", SCRIPT)
areas = importlib.util.module_from_spec(spec)
spec.loader.exec_module(areas)


class ChangedAreasTests(unittest.TestCase):
    def test_platform_consumers(self):
        cases = (
            (("CrestDesktop/ui/app/src/menus.ts", "Documentation/ReleaseNotes/changes/menus.json"), {"desktop"}),
            (("CrestEngines/Chromium/Layers/Desktop/Patches/series",), {"desktop"}),
            (("CrestEngines/Chromium/Layers/Windows/Overlay/chrome/app/theme/crest/BRANDING",), {"desktop"}),
            (("CrestEngines/Chromium/Hosts/win-x64.json",), {"desktop"}),
            (("CrestEngines/Chromium/Apple/CrestChromiumHost.h",), {"mac"}),
            (("CrestEngines/Chromium/Overlay/chrome/browser/ui/crest/crest_engine_page.cc",), {"mac", "desktop"}),
            (("CrestMac/App/BrowserMacApplication.swift",), {"mac"}),
            (("CrestMobile/App/BrowserMobileApplication.swift", "CrestShareExtension/ShareController.swift"), {"ios"}),
            (("CrestShared/Resources/Localizable.xcstrings", "Crest.xcodeproj/project.pbxproj"), {"mac", "ios"}),
            (("CrestCore/src/CrestCore/Application/App/CrestApp.cs",), {"mac", "ios", "desktop"}),
            (("CrestContracts/include/crest_engine_contract.h",), {"mac", "ios", "desktop"}),
            (("CrestMac/Browser.swift", "CrestDesktop/ui/app/src/menu.ts"), {"mac", "desktop"}),
        )
        for paths, expected in cases:
            with self.subTest(paths=paths):
                self.assertEqual(areas.affected_platforms(list(paths)), expected)
                self.assertEqual(areas.affected_platforms(list(paths), release=True), expected)

    def test_docs_and_generated_metadata_do_not_trigger_builds(self):
        paths = ["README.md", "Documentation/ARCHITECTURE.md", "HelpCenter/package.json",
                 "Documentation/ReleaseNotes/changes/example.json", "Config/Version.xcconfig",
                 "Crest.xcodeproj/project.pbxproj"]
        self.assertEqual(areas.affected_platforms(paths), set())
        self.assertEqual(areas.affected_platforms(paths, release=True), set())

    def test_ci_validates_packaging_workflows_and_test_sources_without_shipping_them(self):
        cases = (
            (".github/workflows/windows-release.yml", {"desktop"}),
            (".github/workflows/ci.yml", {"mac", "ios", "desktop"}),
            ("CrestCore/tests/CrestCore.Tests/AppTests.cs", {"mac", "ios", "desktop"}),
        )
        for path, expected in cases:
            with self.subTest(path=path):
                self.assertEqual(areas.affected_platforms([path]), expected)
                self.assertEqual(areas.affected_platforms([path], release=True), set())

    def test_unknown_diff_builds_every_app(self):
        self.assertEqual(areas.affected_platforms(None), {"mac", "ios", "desktop"})

    def test_a_move_selects_the_old_and_new_platform(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            def git(*arguments):
                subprocess.run(["git", "-C", temp, *arguments], check=True, capture_output=True)

            git("init")
            (root / "CrestMac").mkdir()
            (root / "CrestMac/file.swift").write_text("test")
            git("add", "--all")
            git("-c", "user.name=Test", "-c", "user.email=test@example.invalid", "commit", "-m", "Base")
            (root / "CrestMobile").mkdir()
            git("mv", "CrestMac/file.swift", "CrestMobile/file.swift")
            git("-c", "user.name=Test", "-c", "user.email=test@example.invalid", "commit", "-m", "Move")
            paths = subprocess.check_output(
                [sys.executable, str(SCRIPT), "--base", "HEAD^1"], cwd=temp, text=True,
            )
        self.assertEqual(paths.splitlines(), ["mac=true", "ios=true", "desktop=false"])


if __name__ == "__main__":
    unittest.main()
