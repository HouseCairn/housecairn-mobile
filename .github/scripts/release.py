#!/usr/bin/env python3
"""Values of a release build of the app (lot 9 of docs/plan.md, ADR 0021).

Run by the `plan` job of .github/workflows/ios-release.yml, on a pushed
version tag. Standard library only; tests: test_release.py.

  release.py version <tag> [pubspec.yaml]
      Checks that the tag is `v` followed by the version name of pubspec.yaml
      (`version: X.Y.Z+N`, without the `+N`), and prints X.Y.Z. Exit 1 when
      they differ: a release is never built for another version.

  release.py build-number <testflight run number> <run number> <run attempt>
      Prints the build number of the release: `T.R.A`, where T is the highest
      run number of ios-testflight.yml (whose run number is the build number
      of every TestFlight build), R and A the run number and attempt of the
      release workflow. `T.R.A` is above every TestFlight build sent so far
      (they are at most T) and below the next one (T + 1), so a later
      TestFlight build is never refused for a lower number; R and A make two
      releases, or two attempts of one, differ.

  release.py testflight-run-number
      Reads the highest run number of ios-testflight.yml from the GitHub API
      ($GITHUB_API_URL, $GITHUB_REPOSITORY, $GH_TOKEN, needs `actions: read`)
      and prints it; 0 when the workflow has never run.

  release.py notes <version> [CHANGELOG.md]
      Prints the section of CHANGELOG.md for this version (a heading
      `## X.Y.Z`, `## [X.Y.Z]` or `## vX.Y.Z`, optionally followed by a date),
      without its heading. Exit 3 when there is no CHANGELOG.md: the release
      then gets the notes GitHub generates. Exit 1 when CHANGELOG.md exists
      without a section for this version, or with an empty one.
"""

import json
import os
import re
import sys
import urllib.request
from pathlib import Path

TAG = re.compile(r"^v(\d+\.\d+\.\d+)$")
PUBSPEC_VERSION = re.compile(r"^version:\s*['\"]?(\d+\.\d+\.\d+)(\+\d+)?['\"]?\s*$", re.M)
COUNTER = re.compile(r"^[1-9]\d*$")
NO_CHANGELOG = 3


class ReleaseError(Exception):
    pass


def check_version(tag: str, pubspec: str) -> str:
    found = TAG.match(tag)
    if not found:
        raise ReleaseError(f"the tag {tag!r} is not of the form vX.Y.Z")
    versions = PUBSPEC_VERSION.findall(pubspec)
    if len(versions) != 1:
        raise ReleaseError("pubspec.yaml must hold one line `version: X.Y.Z+N`")
    name = versions[0][0]
    if found.group(1) != name:
        raise ReleaseError(f"the tag {tag} does not match the version {name} of pubspec.yaml")
    return name


def build_number(testflight: str, run: str, attempt: str) -> str:
    if not re.match(r"^(0|[1-9]\d*)$", testflight):
        raise ReleaseError(f"the TestFlight run number {testflight!r} is not a number")
    for label, value in (("run number", run), ("run attempt", attempt)):
        if not COUNTER.match(value):
            raise ReleaseError(f"the {label} {value!r} is not a positive number")
    return f"{testflight}.{run}.{attempt}"


def testflight_run_number() -> int:
    api = os.environ.get("GITHUB_API_URL", "https://api.github.com")
    repository = os.environ["GITHUB_REPOSITORY"]
    url = f"{api}/repos/{repository}/actions/workflows/ios-testflight.yml/runs?per_page=20"
    request = urllib.request.Request(
        url,
        headers={
            "Authorization": "Bearer " + os.environ["GH_TOKEN"],
            "Accept": "application/vnd.github+json",
            "X-GitHub-Api-Version": "2022-11-28",
        },
    )
    with urllib.request.urlopen(request, timeout=30) as response:
        runs = json.load(response).get("workflow_runs", [])
    return max((int(run["run_number"]) for run in runs), default=0)


def notes(version: str, changelog: str) -> str:
    heading = re.compile(
        r"^##\s+\[?v?" + re.escape(version) + r"\]?(\s.*)?$",
    )
    lines = changelog.splitlines()
    start = next((i for i, line in enumerate(lines) if heading.match(line)), None)
    if start is None:
        raise ReleaseError(f"CHANGELOG.md has no section `## {version}`")
    body = []
    for line in lines[start + 1 :]:
        if re.match(r"^##\s", line):
            break
        body.append(line)
    text = "\n".join(body).strip()
    if not text:
        raise ReleaseError(f"the section {version} of CHANGELOG.md is empty")
    return text + "\n"


def main(argv: list[str]) -> int:
    try:
        if len(argv) in (2, 3) and argv[0] == "version":
            pubspec = Path(argv[2] if len(argv) == 3 else "pubspec.yaml")
            print(check_version(argv[1], pubspec.read_text(encoding="utf-8")))
        elif len(argv) == 4 and argv[0] == "build-number":
            print(build_number(argv[1], argv[2], argv[3]))
        elif len(argv) == 1 and argv[0] == "testflight-run-number":
            print(testflight_run_number())
        elif len(argv) in (2, 3) and argv[0] == "notes":
            path = Path(argv[2] if len(argv) == 3 else "CHANGELOG.md")
            if not path.exists():
                print(f"{path} does not exist: the release gets generated notes.", file=sys.stderr)
                return NO_CHANGELOG
            sys.stdout.write(notes(argv[1], path.read_text(encoding="utf-8")))
        else:
            print(__doc__, file=sys.stderr)
            return 2
    except ReleaseError as error:
        print(f"::error::{error}")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
