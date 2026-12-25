#!/usr/bin/env python3
"""Checks the committed configuration of the TestFlight workflow (lot 1b).

Run by the `plan` job of .github/workflows/ios-testflight.yml on every event,
pull requests included, so a broken export options file is seen before a merge
and not on the first upload. Standard library only.

Checks:
- ios/ExportOptions-testflight.plist parses, uploads to App Store Connect with
  automatic signing, and holds no teamID (it is added at run time);
- ios/ExportOptions-release.plist (release builds, ios-release.yml, ADR 0021)
  differs from it by its destination only: the signed .ipa is written to disk
  (destination export) instead of being uploaded by xcodebuild;
- ios/Runner/Info.plist takes its build number and version from Flutter, so the
  number given by the workflow reaches the build, and declares the export
  compliance: ITSAppUsesNonExemptEncryption is true and
  ITSEncryptionExportComplianceCode is the code App Store Connect assigned to
  the approved encryption documentation (ADR 0009 and 0017);
- the secrets of the signed build (ADR 0021): .github/workflows/ios-sign.yml
  declares the four secrets of the `testflight` environment as required
  workflow_call secrets and reads no other secret, and every job that calls it
  passes exactly these four by name (`NAME: ${{ secrets.NAME }}`), never
  `secrets: inherit` nor nothing. A called workflow gets only the secrets its
  caller passes, even in its own environment: a caller that passes none makes
  every upload fail on empty secrets.

The workflow files are read line by line (no YAML library): the check expects
the block style these files use, two spaces per level.

Usage: check_testflight_config.py [repository root]   (default: current directory)
"""

import plistlib
import re
import sys
from pathlib import Path

SIGN_WORKFLOW = ".github/workflows/ios-sign.yml"
SIGN_SECRETS = ("ASC_KEY_ID", "ASC_ISSUER_ID", "ASC_KEY_P8", "APPLE_TEAM_ID")

EXPECTED_EXPORT = {
    "method": "app-store-connect",
    "destination": "upload",
    "signingStyle": "automatic",
    "manageAppVersionAndBuildNumber": False,
}
# Release builds sign exactly as TestFlight builds; only the destination differs.
EXPECTED_RELEASE_EXPORT = {**EXPECTED_EXPORT, "destination": "export"}
EXPECTED_INFO = {
    "CFBundleVersion": "$(FLUTTER_BUILD_NUMBER)",
    "CFBundleShortVersionString": "$(FLUTTER_BUILD_NAME)",
}
# Not a secret: it is in the Info.plist of every published build. Without it each
# TestFlight upload is refused as "Invalid Export Compliance Code" (ADR 0017).
EXPORT_COMPLIANCE_CODE = "170eb2c6-6b76-442c-9ee2-fd1d7b2cd66e"


def check(root: Path) -> list[str]:
    errors: list[str] = []
    export_path = root / "ios" / "ExportOptions-testflight.plist"
    release_path = root / "ios" / "ExportOptions-release.plist"
    info_path = root / "ios" / "Runner" / "Info.plist"
    try:
        export = plistlib.loads(export_path.read_bytes())
        release = plistlib.loads(release_path.read_bytes())
        info = plistlib.loads(info_path.read_bytes())
    except (OSError, plistlib.InvalidFileException, ValueError) as error:
        return [f"cannot read a property list: {error}"]

    for path, options, expected in (
        (export_path, export, EXPECTED_EXPORT),
        (release_path, release, EXPECTED_RELEASE_EXPORT),
    ):
        for key, value in expected.items():
            if options.get(key) != value:
                errors.append(f"{path.name}: {key} is {options.get(key)!r}, expected {value!r}")
        if "teamID" in options:
            errors.append(f"{path.name}: teamID must not be committed (added at run time)")
    others = {key: value for key, value in release.items() if key != "destination"}
    if others != {key: value for key, value in export.items() if key != "destination"}:
        errors.append(f"{release_path.name}: must differ from {export_path.name} by its destination only")
    for key, value in EXPECTED_INFO.items():
        if info.get(key) != value:
            errors.append(f"Info.plist: {key} is {info.get(key)!r}, expected {value!r}")
    # The app embeds libsodium (true since lot 5a, ADR 0009) and Apple approved its
    # encryption documentation: the code must be in the Info.plist (ADR 0017).
    if info.get("ITSAppUsesNonExemptEncryption") is not True:
        errors.append("Info.plist: ITSAppUsesNonExemptEncryption must be true")
    if info.get("ITSEncryptionExportComplianceCode") != EXPORT_COMPLIANCE_CODE:
        errors.append(
            "Info.plist: ITSEncryptionExportComplianceCode is "
            f"{info.get('ITSEncryptionExportComplianceCode')!r}, expected {EXPORT_COMPLIANCE_CODE!r}"
        )
    errors.extend(check_sign_secrets(root))
    return errors


def _yaml_lines(text: str) -> list[tuple[int, str]]:
    """(indent, content) of each line that is neither blank nor a comment."""
    lines = []
    for raw in text.splitlines():
        content = raw.strip()
        if content and not content.startswith("#"):
            lines.append((len(raw) - len(raw.lstrip(" ")), content))
    return lines


def _block(lines: list[tuple[int, str]], index: int) -> list[int]:
    """Indexes of the lines nested under the key at `index`."""
    indent = lines[index][0]
    nested = []
    for other in range(index + 1, len(lines)):
        if lines[other][0] <= indent:
            break
        nested.append(other)
    return nested


def _key(content: str) -> tuple[str, str]:
    key, _, value = content.partition(":")
    return key.strip(), value.split(" #", 1)[0].strip()


def _child(lines: list[tuple[int, str]], index: int, name: str) -> int | None:
    """Index of the direct child `name:` of the key at `index`, if any."""
    nested = _block(lines, index)
    if not nested:
        return None
    level = lines[nested[0]][0]
    for other in nested:
        if lines[other][0] == level and _key(lines[other][1])[0] == name:
            return other
    return None


def check_sign_secrets(root: Path) -> list[str]:
    errors: list[str] = []
    workflows = root / ".github" / "workflows"
    sign_path = root / SIGN_WORKFLOW
    try:
        sign_text = sign_path.read_text(encoding="utf-8")
    except OSError as error:
        return [f"cannot read {SIGN_WORKFLOW}: {error}"]
    expected = set(SIGN_SECRETS)

    # The called side: the four secrets are declared and required, no other is read.
    lines = _yaml_lines(sign_text)
    on = next((i for i, (indent, content) in enumerate(lines) if indent == 0 and content == "on:"), None)
    call = _child(lines, on, "workflow_call") if on is not None else None
    declared_at = _child(lines, call, "secrets") if call is not None else None
    declared: dict[str, bool] = {}
    if declared_at is not None:
        nested = _block(lines, declared_at)
        level = lines[nested[0]][0] if nested else 0
        for index in nested:
            if lines[index][0] == level:
                required = _child(lines, index, "required")
                declared[_key(lines[index][1])[0]] = (
                    required is not None and _key(lines[required][1])[1] == "true"
                )
    if set(declared) != expected:
        errors.append(
            f"ios-sign.yml: on.workflow_call.secrets declares {sorted(declared)}, expected {sorted(expected)}"
        )
    for name, required in sorted(declared.items()):
        if not required:
            errors.append(f"ios-sign.yml: the workflow_call secret {name} must be required: true")
    read = {m for _, content in lines for m in re.findall(r"\bsecrets\.([A-Za-z_][A-Za-z0-9_]*)", content)}
    if read - expected:
        errors.append(f"ios-sign.yml: reads secrets {sorted(read - expected)}, only {sorted(expected)} are passed")

    # The callers: every job that calls ios-sign.yml passes exactly the four, by name.
    callers = 0
    for path in sorted(workflows.glob("*.y*ml")):
        lines = _yaml_lines(path.read_text(encoding="utf-8"))
        for index, (indent, content) in enumerate(lines):
            key, value = _key(content)
            if key != "uses" or value != "./" + SIGN_WORKFLOW:
                continue
            callers += 1
            job = next((i for i in range(index - 1, -1, -1) if lines[i][0] < indent), None)
            name = _key(lines[job][1])[0] if job is not None else "?"
            where = f"{path.name}: job {name} calls ios-sign.yml"
            passed_at = _child(lines, job, "secrets") if job is not None else None
            if passed_at is None:
                errors.append(f"{where} without `secrets:`; its job would get empty secrets")
                continue
            if _key(lines[passed_at][1])[1]:
                errors.append(
                    f"{where} with `secrets: {_key(lines[passed_at][1])[1]}`; "
                    f"pass {', '.join(SIGN_SECRETS)} by name instead"
                )
                continue
            passed: set[str] = set()
            for other in _block(lines, passed_at):
                found = re.fullmatch(
                    r"([A-Za-z_][A-Za-z0-9_]*):\s*\$\{\{\s*secrets\.([A-Za-z_][A-Za-z0-9_]*)\s*\}\}",
                    lines[other][1],
                )
                if not found or found.group(1) != found.group(2):
                    errors.append(f"{where}: `{lines[other][1]}` is not NAME: ${{{{ secrets.NAME }}}}")
                    continue
                passed.add(found.group(1))
            if passed != expected:
                errors.append(f"{where} passing {sorted(passed)}, expected {sorted(expected)}")
    if callers == 0:
        errors.append("no workflow calls ios-sign.yml: the check of its secrets checks nothing")
    return errors


def main() -> int:
    root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path.cwd()
    errors = check(root)
    for error in errors:
        print(f"::error::{error}")
    if errors:
        return 1
    print(
        "TestFlight and release configuration: export options, Info.plist and the secrets "
        "passed to ios-sign.yml are as expected."
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
