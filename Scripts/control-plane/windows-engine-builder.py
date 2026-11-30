#!/usr/bin/env python3
"""Build and publish the Windows engine a Crest commit needs, on the persistent Windows builder.

The builder keeps one prepared Chromium tree for each preparation (the pinned
source and the script that prepares it) and moves the Windows host in that
tree from one engine revision to the next, so a change to Crest's patches or
layers compiles incrementally instead of from a fresh source. Applying a host
never reverses the one before it, so the builder records which commit's host
the tree holds and first takes that host back out, file by file, checked
against the hashes that commit reviewed.
"""

import argparse
import hashlib
import importlib
import io
import json
import os
import shutil
import subprocess
import sys
import tarfile
import tempfile
from pathlib import Path

import chromium_artifact
import chromium_engine
import chromium_fork
from repository import REPOSITORY

HOST = "win-x64"
REPO = Path(__file__).resolve().parents[2]
SCRIPTS = REPO / "Scripts/control-plane"
MARKER = "installed-host.json"
# What a host's inputs and the scripts that read them need from an earlier commit.
HOST_PATHS = ("Scripts/control-plane", "CrestEngines/Chromium", "CrestContracts/include",
              "CrestCore/native/ContentFilter/include")


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def run(*command, cwd=REPO):
    print("+", " ".join(str(part) for part in command), flush=True)
    subprocess.run([str(part) for part in command], cwd=cwd, check=True)


def head_commit() -> str:
    return subprocess.run(["git", "rev-parse", "HEAD"], cwd=REPO, check=True,
                          capture_output=True, text=True).stdout.strip()


def export_commit(commit: str, destination: Path):
    """Write the host inputs and scripts of `commit` under `destination`."""
    have = subprocess.run(["git", "cat-file", "-e", f"{commit}^{{commit}}"], cwd=REPO).returncode == 0
    if not have:
        run("git", "fetch", "--no-tags", "--depth=1", "origin", commit)
    archive = subprocess.run(["git", "archive", "--format=tar", commit, *HOST_PATHS], cwd=REPO,
                             check=True, capture_output=True).stdout
    with tarfile.open(fileobj=io.BytesIO(archive)) as tar:
        tar.extractall(destination, filter="data")


def load_engine_module(repo: Path):
    """`chromium_engine` and `chromium_host` as `repo` wrote them."""
    names = ("chromium_engine", "chromium_host")
    saved = {name: sys.modules.pop(name, None) for name in names}
    sys.path.insert(0, str(repo / "Scripts/control-plane"))
    try:
        engine = importlib.import_module("chromium_engine")
        host = importlib.import_module("chromium_host")
        return engine, host
    finally:
        sys.path.pop(0)
        for name, module in saved.items():
            if module is None:
                sys.modules.pop(name, None)
            else:
                sys.modules[name] = module


def remove_host(repo: Path, source: Path) -> int:
    """Reverse `repo`'s Windows host out of `source`, back to the pinned files."""
    engine, host = load_engine_module(repo)
    inputs = engine.host_inputs(repo, HOST)
    sections = engine.patch_sections(engine.host_patch(repo, HOST))
    restored = 0
    for name, hashes in inputs.items():
        path = source / name
        if not path.is_file() or digest(path) != hashes["after"]:
            continue
        with tempfile.TemporaryDirectory() as scratch_root:
            scratch = Path(scratch_root) / name
            scratch.parent.mkdir(parents=True)
            shutil.copyfile(path, scratch)
            # A later section applies to an earlier one's result, so they come out in reverse.
            for _, section in reversed([s for s in sections if s[0] == name]):
                subprocess.run([host.patch_tool(), "--batch", "--fuzz=0", "-R", "-p1", "-s"],
                               input=section.encode("utf-8"), cwd=scratch_root, check=True)
            if digest(scratch) != hashes["before"]:
                raise SystemExit(f"{name} did not reverse to its pinned contents")
            shutil.copyfile(scratch, path)
        restored += 1
    return restored


def switch_host(source: Path, commit: str, key: str):
    """Leave `source` holding this commit's Windows host."""
    marker = source.parent / MARKER
    installed = json.loads(marker.read_text(encoding="utf-8")) if marker.is_file() else None
    if installed and installed.get("key") == key and installed.get("applied"):
        print(f"The tree already holds engine {key[:16]}'s host.")
        return
    if installed:
        with tempfile.TemporaryDirectory() as earlier:
            export_commit(installed["commit"], Path(earlier))
            restored = remove_host(Path(earlier), source)
        print(f"Took {installed['commit'][:9]}'s host out of {restored} files.")
    # Recorded before applying, so an interrupted apply is taken back out next time.
    marker.write_text(json.dumps({"commit": commit, "key": key, "applied": False}), encoding="utf-8")
    run(sys.executable, SCRIPTS / "apply-chromium-host.py", "--source", source, "--host", HOST, "--apply")
    marker.write_text(json.dumps({"commit": commit, "key": key, "applied": True}), encoding="utf-8")


def remove_other_sources(sources: Path, keep: Path):
    """Delete the trees of earlier preparations once this one has built."""
    for tree in sources.iterdir():
        if tree.is_dir() and tree != keep:
            print(f"Removing the earlier preparation {tree.name}")
            shutil.rmtree(tree)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--workspace", type=Path, default=os.environ.get("CREST_CHROMIUM_WORKSPACE"),
                        help="The builder's own directory for Chromium sources and downloads")
    parser.add_argument("--repository", default=os.environ.get("GITHUB_REPOSITORY", REPOSITORY))
    parser.add_argument("--jobs", type=int, default=int(os.environ.get("JOBS", "8")))
    parser.add_argument("--dry-run", action="store_true", help="Build and package without publishing")
    args = parser.parse_args()
    if not args.workspace:
        raise SystemExit("Set CREST_CHROMIUM_WORKSPACE or pass --workspace")
    workspace = chromium_fork.validate_workspace(Path(args.workspace), REPO)

    key = chromium_engine.engine_key(REPO, HOST)
    tag = chromium_engine.release_tag(key, HOST)
    if chromium_artifact.release_ready(chromium_artifact.published_release(args.repository, key, HOST), key, HOST):
        print(f"{tag} is already published.")
        return

    lock = json.loads((REPO / chromium_engine.ENGINE / "source.lock.json").read_text(encoding="utf-8"))
    sources = workspace / "sources"
    tree = sources / chromium_fork.preparation_key(REPO, lock)[:16]
    source = tree / "src"
    if not source.is_dir():
        run(sys.executable, SCRIPTS / "prepare-chromium.py", "--source", source,
            "--downloads", workspace / "downloads", "--host", HOST)

    switch_host(source, head_commit(), key)
    run(sys.executable, SCRIPTS / "configure-chromium.py", "--source", source, "--configuration", "performance")
    run(sys.executable, SCRIPTS / "build-chromium-baseline.py", "--source", source, "--jobs", args.jobs)
    publish = [sys.executable, SCRIPTS / "publish-chromium-engine.py", "--source", source, "--host", HOST,
               "--ninja", source / "third_party/ninja/ninja.exe", "--repository", args.repository]
    run(*publish, *(["--dry-run"] if args.dry_run else []))
    remove_other_sources(sources, tree)


if __name__ == "__main__":
    main()
