#!/usr/bin/env python3
"""Tests of check_background_tasks.py (standard library only, no network).

Each case copies the three files the check reads into a throwaway directory,
changes one thing and runs the check on it. The repository itself must pass.

Usage: python3 .github/scripts/test_check_background_tasks.py
"""

import plistlib
import shutil
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import check_background_tasks as cbt  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
FILES = (
    Path("ios/Runner/Info.plist"),
    Path("ios/Runner/AppDelegate.swift"),
    Path("lib/sync/background_sync.dart"),
)
FAMILY_SYNC = "app.housecairn.mobile.familySync"

LOOP = """    let permitted =
      Bundle.main.object(forInfoDictionaryKey: "BGTaskSchedulerPermittedIdentifiers")
      as? [String] ?? []
    for identifier in permitted {
      // 15 minutes, the period the Dart side asks: on iOS, the earliest
      // date of the next run, which the system may push back.
      WorkmanagerPlugin.registerPeriodicTask(
        withIdentifier: identifier, earliestBeginInSeconds: NSNumber(value: 15 * 60))
    }
"""


class CheckBackgroundTasks(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = Path(tempfile.mkdtemp())
        for rel in FILES:
            (self.tmp / rel).parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ROOT / rel, self.tmp / rel)
        self.delegate = self.tmp / FILES[1]
        self.assertIn(LOOP, self.delegate.read_text(encoding="utf-8"), "the loop of AppDelegate.swift changed")

    def tearDown(self) -> None:
        shutil.rmtree(self.tmp)

    def edit_delegate(self, old: str, new: str) -> None:
        text = self.delegate.read_text(encoding="utf-8")
        self.assertIn(old, text)
        self.delegate.write_text(text.replace(old, new, 1), encoding="utf-8")

    def set_permitted(self, identifiers: object) -> None:
        path = self.tmp / FILES[0]
        info = plistlib.loads(path.read_bytes())
        info[cbt.PERMITTED_KEY] = identifiers
        path.write_bytes(plistlib.dumps(info))

    def test_repository_passes(self) -> None:
        self.assertEqual(cbt.check(ROOT), [])

    def test_copy_passes(self) -> None:
        self.assertEqual(cbt.check(self.tmp), [])

    def test_no_registration_fails(self) -> None:
        # The state of ac3f074: only registerLaunchHandlers.
        self.edit_delegate(LOOP, "")
        errors = cbt.check(self.tmp)
        self.assertEqual(len(errors), 1)
        self.assertIn(FAMILY_SYNC, errors[0])

    def test_loop_in_a_comment_fails(self) -> None:
        commented = "".join(f"// {line}\n" for line in LOOP.splitlines())
        self.edit_delegate(LOOP, commented)
        self.assertEqual(len(cbt.check(self.tmp)), 1)

    def test_loop_after_return_fails(self) -> None:
        self.edit_delegate(LOOP, "")
        self.edit_delegate(
            "    return super.application(application, didFinishLaunchingWithOptions: launchOptions)\n  }\n",
            "    return super.application(application, didFinishLaunchingWithOptions: launchOptions)\n  }\n\n"
            "  func later() {\n" + LOOP + "  }\n",
        )
        self.assertEqual(len(cbt.check(self.tmp)), 1)

    def test_loop_without_reading_the_list_fails(self) -> None:
        self.edit_delegate('forInfoDictionaryKey: "BGTaskSchedulerPermittedIdentifiers"', 'forInfoDictionaryKey: "Other"')
        self.assertEqual(len(cbt.check(self.tmp)), 1)

    def test_registration_by_name_passes(self) -> None:
        self.edit_delegate(
            LOOP,
            f'    WorkmanagerPlugin.registerPeriodicTask(withIdentifier: "{FAMILY_SYNC}")\n',
        )
        self.assertEqual(cbt.check(self.tmp), [])

    def test_identifier_registered_by_name_only_once_fails_for_another(self) -> None:
        self.edit_delegate(
            LOOP,
            f'    WorkmanagerPlugin.registerPeriodicTask(withIdentifier: "{FAMILY_SYNC}")\n',
        )
        self.set_permitted([FAMILY_SYNC, "app.housecairn.mobile.other"])
        errors = cbt.check(self.tmp)
        self.assertEqual(len(errors), 1)
        self.assertIn("app.housecairn.mobile.other", errors[0])

    def test_family_sync_not_permitted_fails(self) -> None:
        self.set_permitted(["app.housecairn.mobile.other"])
        errors = cbt.check(self.tmp)
        self.assertEqual(len(errors), 1)
        self.assertIn("familySyncTask", errors[0])

    def test_empty_list_fails(self) -> None:
        self.set_permitted([])
        self.assertTrue(any("non-empty" in e for e in cbt.check(self.tmp)))

    def test_dart_constant_missing_fails(self) -> None:
        dart = self.tmp / FILES[2]
        dart.write_text(dart.read_text(encoding="utf-8").replace("const familySyncTask", "const otherTask"))
        self.assertTrue(any("familySyncTask" in e for e in cbt.check(self.tmp)))


if __name__ == "__main__":
    unittest.main(verbosity=2)
