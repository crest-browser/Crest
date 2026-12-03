#!/usr/bin/env python3
"""Recover the original installer and build number from an existing release."""

import argparse
import hashlib
import pathlib
import plistlib
import re
import shutil
import subprocess
import tempfile


def installer_build(installer: pathlib.Path, version: str, channel: str) -> str:
    with tempfile.TemporaryDirectory() as mountpoint:
        subprocess.run(
            ["hdiutil", "attach", str(installer), "-readonly", "-nobrowse", "-mountpoint", mountpoint],
            stdout=subprocess.DEVNULL, check=True,
        )
        try:
            app = pathlib.Path(mountpoint) / "Crest.app"
            subprocess.run(["codesign", "--verify", "--deep", "--strict", str(app)], check=True)
            with (app / "Contents/Info.plist").open("rb") as stream:
                info = plistlib.load(stream)
            for key, expected in (
                ("CFBundleIdentifier", "com.pauldavis.crest"),
                ("CFBundleShortVersionString", version),
                ("CrestDefaultUpdateChannel", channel),
            ):
                if info.get(key) != expected:
                    raise ValueError(f"Published installer has {key}={info.get(key)!r}, expected {expected!r}")
            build = info.get("CFBundleVersion")
            if not isinstance(build, str) or re.fullmatch(r"[1-9][0-9]*", build) is None:
                raise ValueError(f"Invalid CFBundleVersion in published installer: {build!r}")
            return build
        finally:
            subprocess.run(["hdiutil", "detach", mountpoint], stdout=subprocess.DEVNULL, check=True)


def recover_installer(args: argparse.Namespace) -> str | None:
    release = subprocess.run(
        ["gh", "api", "--include", f"repos/{args.repository}/releases/tags/{args.tag}",
         "--jq", "[.draft, .prerelease] | @tsv"],
        capture_output=True, text=True,
    )
    status = release.stdout.splitlines()
    if status and re.match(r"^HTTP/\S+ 404\b", status[0]):
        return None
    if release.returncode:
        raise RuntimeError(release.stderr.strip())
    expected_visibility = "false\tfalse" if args.channel == "stable" else "false\ttrue"
    if not status or status[-1] != expected_visibility:
        raise ValueError(f"Unexpected release visibility for {args.tag}")

    ref = f"refs/tags/{args.tag}"
    remote = subprocess.check_output(["git", "ls-remote", "origin", ref, f"{ref}^{{}}"], text=True)
    commits = {name: sha for sha, name in (line.split() for line in remote.splitlines())}
    if commits.get(f"{ref}^{{}}", commits.get(ref)) != args.source_sha:
        raise ValueError(f"Published release tag {args.tag} does not name {args.source_sha}")

    installer = f"Installer-{args.asset_base}.dmg"
    checksum = f"Checksum-{args.asset_base}.dmg.sha256"
    # Verify the downloaded pair before putting the installer in the feed's staging directory.
    with tempfile.TemporaryDirectory() as download:
        subprocess.run(
            ["gh", "release", "download", args.tag, "--repo", args.repository,
             "--dir", download, "--pattern", installer, "--pattern", checksum],
            stdout=subprocess.DEVNULL, check=True,
        )
        downloaded_installer = pathlib.Path(download) / installer
        entry = (pathlib.Path(download) / checksum).read_text().split()
        with downloaded_installer.open("rb") as stream:
            digest = hashlib.file_digest(stream, "sha256").hexdigest()
        if entry != [digest, installer]:
            raise ValueError(f"Published checksum does not match {installer}")
        # Final Experimental builds are offered on Experimental and switch the app to Development.
        app_channel = "development" if args.channel == "experimental" else args.channel
        build = installer_build(downloaded_installer, args.version, app_channel)
        args.output.mkdir(parents=True, exist_ok=True)
        # The runner's work files can be replaced. The public release is read-only here.
        shutil.copyfile(downloaded_installer, args.output / installer)
        return build


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repository", required=True)
    parser.add_argument("--tag", required=True)
    parser.add_argument("--source-sha", required=True)
    parser.add_argument("--channel", choices=("stable", "nightly", "development", "experimental"), required=True)
    parser.add_argument("--version", required=True)
    parser.add_argument("--asset-base", required=True)
    parser.add_argument("--output", type=pathlib.Path, required=True)
    build = recover_installer(parser.parse_args())
    if build is not None:
        print(build)


if __name__ == "__main__":
    main()
