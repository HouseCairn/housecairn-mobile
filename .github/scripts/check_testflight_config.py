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
  the approved encryption documentation (ADR 0009 and 0017).

Usage: check_testflight_config.py [repository root]   (default: current directory)
"""

import plistlib
import sys
from pathlib import Path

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
    return errors


def main() -> int:
    root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path.cwd()
    errors = check(root)
    for error in errors:
        print(f"::error::{error}")
    if errors:
        return 1
    print("TestFlight and release configuration: export options and Info.plist are as expected.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
