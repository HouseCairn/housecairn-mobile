#!/usr/bin/env python3
"""Checks that every background task of iOS has its handler at launch.

BGTaskScheduler requires a launch handler for every identifier of
BGTaskSchedulerPermittedIdentifiers, registered before
application(_:didFinishLaunchingWithOptions:) returns. A handler registered
later (workmanager_apple does it when Dart first schedules the task) makes iOS
raise an Objective-C exception, which ends the app; the family sync did so in
the TestFlight build of ac3f074 (docs/adr/0018-background-sync.md).

Run by the checks job of .github/workflows/ci.yml on every event; its tests are
.github/scripts/test_check_background_tasks.py. Standard library only.

Checks:
- ios/Runner/Info.plist lists at least one identifier, and lists
  `familySyncTask` of lib/sync/background_sync.dart, the identifier Dart
  schedules;
- in ios/Runner/AppDelegate.swift, before didFinishLaunchingWithOptions
  returns, every listed identifier is registered with the plugin: by a loop over
  BGTaskSchedulerPermittedIdentifiers read from the bundle that calls
  WorkmanagerPlugin.registerPeriodicTask(withIdentifier:...), or by name
  (registerPeriodicTask or registerBGProcessingTask with the identifier as a
  string literal). Comments do not count.

Usage: check_background_tasks.py [repository root]   (default: current directory)
"""

import plistlib
import re
import sys
from pathlib import Path

PERMITTED_KEY = "BGTaskSchedulerPermittedIdentifiers"
DART_CONSTANT = re.compile(r"""const\s+familySyncTask\s*=\s*['"]([^'"]+)['"]\s*;""")
LAUNCH_START = re.compile(r"didFinishLaunchingWithOptions\s+launchOptions")
LAUNCH_RETURN = re.compile(r"\breturn\s+super\.application\s*\(")
READS_PERMITTED = re.compile(
    r"""Bundle\.main\.object\s*\(\s*forInfoDictionaryKey:\s*"BGTaskSchedulerPermittedIdentifiers"\s*\)"""
)
LOOP_REGISTERS = re.compile(
    r"for\s+(\w+)\s+in\s+\w+\s*\{[^}]*WorkmanagerPlugin\.registerPeriodicTask\s*\(\s*withIdentifier:\s*\1\b",
    re.DOTALL,
)


def strip_comments(swift: str) -> str:
    """Removes the // and /* */ comments of Swift code (not inside strings)."""
    out: list[str] = []
    i, n = 0, len(swift)
    in_string = False
    while i < n:
        c = swift[i]
        if in_string:
            out.append(c)
            if c == "\\" and i + 1 < n:
                out.append(swift[i + 1])
                i += 2
                continue
            if c == '"':
                in_string = False
            i += 1
        elif c == '"':
            in_string = True
            out.append(c)
            i += 1
        elif swift.startswith("//", i):
            end = swift.find("\n", i)
            i = n if end == -1 else end
        elif swift.startswith("/*", i):
            end = swift.find("*/", i + 2)
            i = n if end == -1 else end + 2
        else:
            out.append(c)
            i += 1
    return "".join(out)


def launch_body(swift: str) -> str | None:
    """The code of didFinishLaunchingWithOptions up to its return, comments removed."""
    code = strip_comments(swift)
    start = LAUNCH_START.search(code)
    if not start:
        return None
    end = LAUNCH_RETURN.search(code, start.end())
    if not end:
        return None
    return code[start.end() : end.start()]


def registered_by_name(body: str, identifier: str) -> bool:
    literal = re.escape(f'"{identifier}"')
    return bool(
        re.search(
            r"WorkmanagerPlugin\.(registerPeriodicTask|registerBGProcessingTask)\s*\(\s*withIdentifier:\s*"
            + literal,
            body,
        )
    )


def check(root: Path) -> list[str]:
    errors: list[str] = []
    info_path = root / "ios" / "Runner" / "Info.plist"
    delegate_path = root / "ios" / "Runner" / "AppDelegate.swift"
    dart_path = root / "lib" / "sync" / "background_sync.dart"
    try:
        info = plistlib.loads(info_path.read_bytes())
        swift = delegate_path.read_text(encoding="utf-8")
        dart = dart_path.read_text(encoding="utf-8")
    except (OSError, plistlib.InvalidFileException, ValueError) as error:
        return [f"cannot read a file: {error}"]

    permitted = info.get(PERMITTED_KEY)
    if not isinstance(permitted, list) or not permitted or not all(isinstance(i, str) for i in permitted):
        errors.append(f"Info.plist: {PERMITTED_KEY} must be a non-empty list of strings")
        permitted = []

    match = DART_CONSTANT.search(dart)
    if not match:
        errors.append(f"{dart_path.name}: no `const familySyncTask = '...';`")
    elif match.group(1) not in permitted:
        errors.append(f"Info.plist: {PERMITTED_KEY} does not list familySyncTask {match.group(1)!r}")

    body = launch_body(swift)
    if body is None:
        errors.append(
            f"{delegate_path.name}: no application(_:didFinishLaunchingWithOptions:) "
            "ending with `return super.application(...)`"
        )
        return errors
    by_loop = bool(READS_PERMITTED.search(body)) and bool(LOOP_REGISTERS.search(body))
    for identifier in permitted:
        if not (by_loop or registered_by_name(body, identifier)):
            errors.append(
                f"{delegate_path.name}: {identifier!r} of {PERMITTED_KEY} is not registered "
                "before didFinishLaunchingWithOptions returns"
            )
    return errors


def main() -> int:
    root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path.cwd()
    errors = check(root)
    for error in errors:
        print(f"::error::{error}")
    if errors:
        return 1
    print("Background tasks: every permitted identifier is registered at launch.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
