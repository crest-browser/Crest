#!/usr/bin/env python3
"""Recover a public Mac installer or finish uploading its private release draft."""

import argparse
import hashlib
import json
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


def release_for_source(args: argparse.Namespace) -> dict | None:
    # The REST tag endpoint can miss a draft until its Git tag exists.
    # 'gh release view' also looks up the draft's pending tag name.
    release = subprocess.run(
        ["gh", "release", "view", args.tag, "--repo", args.repository,
         "--json", "databaseId,tagName,isDraft,isPrerelease,targetCommitish,assets"],
        capture_output=True, text=True,
    )
    if release.returncode and release.stderr.strip() != "release not found":
        raise RuntimeError(release.stderr.strip())
    info = None if release.returncode else json.loads(release.stdout)
    if info and (info["tagName"] != args.tag or info["isPrerelease"] != (args.channel != "stable")):
        raise ValueError(f"Unexpected release tag or visibility for {args.tag}")

    ref = f"refs/tags/{args.tag}"
    remote = subprocess.check_output(["git", "ls-remote", "origin", ref, f"{ref}^{{}}"], text=True)
    commits = {name: sha for sha, name in (line.split() for line in remote.splitlines())}
    tagged = commits.get(f"{ref}^{{}}", commits.get(ref))
    needs_tag = args.channel == "stable" or (info is not None and not info["isDraft"])
    if tagged != args.source_sha and (tagged is not None or needs_tag):
        raise ValueError(f"Release tag {args.tag} does not name {args.source_sha}")
    # Stable uses an existing, possibly annotated tag. Rolling drafts name
    # their source explicitly and GitHub creates the tag on publication.
    if info and info["isDraft"] and args.channel != "stable" and info["targetCommitish"] != args.source_sha:
        raise ValueError(f"Draft {args.tag} targets another commit")
    return info


def recover_installer(args: argparse.Namespace) -> str | None:
    release = release_for_source(args)
    if release is None or release["isDraft"]:
        return None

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
        with downloaded_installer.open("rb") as stream:
            digest = hashlib.file_digest(stream, "sha256").hexdigest()
        verify_checksum(pathlib.Path(download) / checksum, installer, digest)
        # Final Experimental builds are offered on Experimental and switch the app to Development.
        app_channel = "development" if args.channel == "experimental" else args.channel
        build = installer_build(downloaded_installer, args.version, app_channel)
        args.output.mkdir(parents=True, exist_ok=True)
        # The runner's work files can be replaced. The public release is read-only here.
        shutil.copyfile(downloaded_installer, args.output / installer)
        return build


def verify_checksum(checksum: pathlib.Path, installer: str, digest: str) -> None:
    if checksum.read_text().split() != [digest, installer]:
        raise ValueError(f"Release checksum does not match {installer}")


def publish_installer(args: argparse.Namespace) -> None:
    files = [args.output / name for name in (
        f"Installer-{args.asset_base}.dmg", f"Checksum-{args.asset_base}.dmg.sha256",
        f"Debug-Symbols-{args.asset_base}.dSYM.zip",
    )]
    digests = {}
    for path in files:
        with path.open("rb") as stream:
            digests[path.name] = hashlib.file_digest(stream, "sha256").hexdigest()
    dmg, checksum, _ = files
    verify_checksum(checksum, dmg.name, digests[dmg.name])

    release = release_for_source(args)
    latest = "--latest" if args.channel == "stable" else "--latest=false"
    metadata = ["--title", args.title, "--notes-file", args.publish_notes, latest]
    if release is None:
        options = ["--verify-tag"] if args.channel == "stable" else ["--prerelease"]
        subprocess.run(["gh", "release", "create", args.tag, *files, "--repo", args.repository,
                        "--target", args.source_sha, *options, *metadata], check=True)
        return
    if not release["isDraft"]:
        raise ValueError(f"{args.tag} is already public; retry with its published installer")

    # The DMG, checksum and symbols belong to the same signed build.
    staged = {asset["name"]: asset for asset in release["assets"]}
    if staged.keys() - digests.keys():
        raise ValueError(f"Unexpected assets on draft {args.tag}")

    def verified(asset: dict) -> bool:
        return asset["state"] == "uploaded" and asset.get("digest") == "sha256:" + digests[asset["name"]]

    missing = [path for path in files if path.name not in staged or not verified(staged[path.name])]
    if missing:
        subprocess.run(["gh", "release", "upload", args.tag, *missing, "--repo", args.repository,
                        "--clobber"], check=True)
    ready = release_for_source(args)
    if (not ready or ready["databaseId"] != release["databaseId"] or not ready["isDraft"]
            or {asset["name"] for asset in ready["assets"]} != digests.keys()
            or not all(verified(asset) for asset in ready["assets"])):
        raise ValueError(f"Could not verify the complete draft asset set for {args.tag}")
    subprocess.run(["gh", "release", "edit", args.tag, "--repo", args.repository,
                    "--draft=false", *metadata], check=True)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repository", required=True)
    parser.add_argument("--tag", required=True)
    parser.add_argument("--source-sha", required=True)
    parser.add_argument("--channel", choices=("stable", "nightly", "development", "experimental"), required=True)
    parser.add_argument("--version", required=True)
    parser.add_argument("--asset-base", required=True)
    parser.add_argument("--output", type=pathlib.Path, required=True)
    parser.add_argument("--publish-notes", type=pathlib.Path)
    parser.add_argument("--title")
    args = parser.parse_args()
    if args.publish_notes:
        if not args.title:
            parser.error("--publish-notes requires --title")
        publish_installer(args)
    else:
        build = recover_installer(args)
        if build is not None:
            print(build)


if __name__ == "__main__":
    main()
