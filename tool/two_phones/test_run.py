#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-only
"""Tests of the parts of run.py that need no phone: ``python3 tool/two_phones/test_run.py``."""

from __future__ import annotations

import subprocess
import sys
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import run  # noqa: E402


class FakePhone:
    """A scripted adb: [root] answers the `adb root` commands in turn, and the
    shell answers uid 0 once [root_after] of them were asked."""

    def __init__(self, root: list[str], uid_after: int = 1) -> None:
        self.root = list(root)
        self.uid_after = uid_after
        self.calls: list[tuple[str, ...]] = []
        self.roots = 0

    def __call__(self, serial: str, *args: str, check: bool = True) -> str:
        self.calls.append(args)
        if args == ("root",):
            self.roots += 1
            return self.root.pop(0) if self.root else "adbd is already running as root"
        if args == ("wait-for-device",):
            return ""
        if args == ("shell", "id", "-u"):
            return "0" if self.roots >= self.uid_after else "2000"
        raise AssertionError(args)


class AdbRoot(unittest.TestCase):
    def run_root(self, phone: FakePhone, **kwargs: int) -> None:
        with mock.patch.object(run, "adb", phone), mock.patch.object(run.time, "sleep"):
            run.adb_root("emulator-5556", **kwargs)

    def test_root_at_once(self) -> None:
        phone = FakePhone(["restarting adbd as root"])
        self.run_root(phone)
        self.assertEqual(phone.roots, 1)

    def test_connection_closed_by_the_restart_is_asked_again(self) -> None:
        phone = FakePhone(["adb: unable to connect for root: closed"], uid_after=2)
        self.run_root(phone, rooted_within=2)
        self.assertEqual(phone.roots, 2)

    def test_device_that_does_not_come_back_is_asked_again(self) -> None:
        phone = FakePhone(["restarting adbd as root"] * 2, uid_after=2)
        self.run_root(phone, rooted_within=2)
        self.assertEqual(phone.roots, 2)

    def test_wait_for_device_that_times_out_is_asked_again(self) -> None:
        phone = FakePhone([])
        real = phone.__call__
        waits = []

        def flaky(serial: str, *args: str, check: bool = True) -> str:
            if args == ("wait-for-device",) and not waits:
                waits.append(1)
                raise subprocess.TimeoutExpired("adb", 120)
            return real(serial, *args, check=check)

        with mock.patch.object(run, "adb", flaky), mock.patch.object(run.time, "sleep"):
            run.adb_root("emulator-5556")
        self.assertEqual(phone.roots, 2)

    def test_never_root_fails_with_the_last_answer(self) -> None:
        phone = FakePhone(["adb: unable to connect for root: closed"] * 3, uid_after=99)
        with self.assertRaisesRegex(RuntimeError, "unable to connect for root: closed"):
            self.run_root(phone, attempts=3, rooted_within=1)
        self.assertEqual(phone.roots, 3)


class InstallBroadcasts(unittest.TestCase):
    def test_waits_for_the_barrier_of_the_broadcast_queues(self) -> None:
        calls = []

        def phone(serial: str, *args: str, check: bool = True, timeout: int = 120) -> str:
            calls.append((args, timeout))
            return "Test barrier failed due to ProcessQueue{...}\nTest barrier passed"

        with mock.patch.object(run, "adb", phone):
            said = run.wait_for_install_broadcasts("emulator-5556", within=300)
        self.assertEqual(calls, [(("shell", "am", "wait-for-broadcast-barrier"), 300)])
        self.assertIn("delivered after", said)

    def test_a_barrier_never_reached_is_said_not_hidden(self) -> None:
        def phone(serial: str, *args: str, check: bool = True, timeout: int = 120) -> str:
            raise subprocess.TimeoutExpired("adb", timeout)

        with mock.patch.object(run, "adb", phone):
            said = run.wait_for_install_broadcasts("emulator-5556", within=5)
        self.assertIn("NOT all delivered after 5s", said)

    def test_an_android_without_the_command_is_said(self) -> None:
        with mock.patch.object(run, "adb", lambda *a, **k: "Unknown command: wait-for-broadcast-barrier"):
            said = run.wait_for_install_broadcasts("emulator-5556")
        self.assertIn("failed", said)


# The lines of the logcat of phone B in the CI job 161229859188 (main,
# 6e0c190f), trimmed: the app started while PACKAGE_ADDED of its install was
# still being delivered, got a new ApplicationInfo, and its activity was
# relaunched.
RELAUNCHED = """\
12-27 17:04:07.549 I/ActivityManager(  522): Start proc 5094:app.housecairn.mobile/u0a193 for next-top-activity {app.housecairn.mobile/app.housecairn.mobile.MainActivity}
12-27 17:04:08.375 E/AppHibernationService(  522): Package app.housecairn.mobile is not installed for user 0
12-27 17:04:11.251 D/UnifiedPush.Plugin( 5094): onAttachedToEngine
12-27 17:04:12.174 D/CarrierSvcBindHelper( 1043): onPackageAdded: app.housecairn.mobile
12-27 17:04:12.340 I/flutter ( 5094): two-phones: role b
12-27 17:04:13.370 D/CarrierSvcBindHelper( 1043): onPackageModified: app.housecairn.mobile
12-27 17:04:13.731 W/System  ( 5094): ClassLoader referenced unknown path:
12-27 17:04:13.978 D/UnifiedPush.Plugin( 5094): onDetachedFromEngine
12-27 17:04:15.601 D/UnifiedPush.Plugin( 5094): onAttachedToEngine
12-27 17:04:16.322 I/flutter ( 5094): two-phones: role b
"""


class RestartEvidence(unittest.TestCase):
    def test_a_relaunch_shows_the_new_application_info_and_the_late_broadcast(self) -> None:
        lines = run.restart_evidence(RELAUNCHED)
        joined = "\n".join(lines)
        self.assertIn("is not installed for user 0", joined)
        self.assertIn("onPackageAdded: app.housecairn.mobile", joined)
        self.assertIn("( 5094): ClassLoader referenced unknown path", joined)
        self.assertIn("onDetachedFromEngine", joined)
        self.assertEqual(sum("two-phones: role b" in l for l in lines), 2)
        self.assertNotIn("onPackageModified", joined)

    def test_one_start_says_nothing(self) -> None:
        once = "\n".join(l for l in RELAUNCHED.splitlines() if "17:04:16" not in l)
        self.assertEqual(run.restart_evidence(once), [])


if __name__ == "__main__":
    unittest.main()
