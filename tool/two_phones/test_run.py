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


if __name__ == "__main__":
    unittest.main()
