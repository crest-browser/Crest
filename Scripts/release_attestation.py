"""Verify a recovered installer's build provenance before signing its update feed."""

import argparse
import os
import pathlib
import subprocess


def verify_installer(path: pathlib.Path, repository: str, source_digest: str, workflow: str,
                     *, stable_tag: str | None = None) -> None:
    command = ["gh", "attestation", "verify", str(path), "--repo", repository,
               "--signer-workflow", f"{repository}/.github/workflows/{workflow}",
               "--source-digest", source_digest]
    if stable_tag:
        # Stable can be retried by another run for its existing, versioned tag.
        subprocess.run([*command, "--source-ref", f"refs/tags/{stable_tag}"],
                       stdout=subprocess.DEVNULL, check=True)
        return
    # Rolling release tags belong to a single Actions run. A failed-job retry
    # can recover a build from an earlier attempt within that run.
    attempts = subprocess.check_output(
        [*command, "--format", "json", "--jq", ".[].verificationResult.signature.certificate.runInvocationURI"],
        text=True,
    ).splitlines()
    prefix = f"{os.environ['GITHUB_SERVER_URL']}/{repository}/actions/runs/{os.environ['GITHUB_RUN_ID']}/attempts/"
    if not any(uri.startswith(prefix) and uri[len(prefix):].isdecimal() for uri in attempts):
        raise ValueError("The installer was not attested by this release run")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("installer", type=pathlib.Path)
    parser.add_argument("--repository", required=True)
    parser.add_argument("--source-digest", required=True)
    parser.add_argument("--workflow", required=True)
    args = parser.parse_args()
    verify_installer(args.installer, args.repository, args.source_digest, args.workflow)
