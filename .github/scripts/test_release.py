#!/usr/bin/env python3
"""Tests of release.py: tag and pubspec version, build number, release notes.
No network. Run in CI: python3 .github/scripts/test_release.py"""

import contextlib
import io
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import release  # noqa: E402

PUBSPEC = "name: housecairn_mobile\npublish_to: 'none'\nversion: 1.0.0+1\n\nenvironment:\n  sdk: ^3.0.0\n"


class Version(unittest.TestCase):
    def test_tag_equal_to_the_version_name(self):
        self.assertEqual(release.check_version("v1.0.0", PUBSPEC), "1.0.0")

    def test_version_without_build_number(self):
        self.assertEqual(release.check_version("v2.3.4", "version: 2.3.4\n"), "2.3.4")

    def test_other_version_refused(self):
        for tag in ("v1.0.1", "v1.1.0", "v10.0.0", "v0.1.0"):
            with self.subTest(tag=tag), self.assertRaises(release.ReleaseError):
                release.check_version(tag, PUBSPEC)

    def test_malformed_tags_refused(self):
        for tag in ("1.0.0", "v1.0", "v1.0.0-rc.1", "v1.0.0+1", "v1.0.0.1", "V1.0.0", "v01.0.0x", "v1.0.0 "):
            with self.subTest(tag=tag), self.assertRaises(release.ReleaseError):
                release.check_version(tag, PUBSPEC)

    def test_pubspec_without_or_with_two_versions_refused(self):
        for text in ("name: x\n", "version: 1.0.0+1\nversion: 1.0.0+2\n", "version: 1.0+1\n"):
            with self.subTest(text=text), self.assertRaises(release.ReleaseError):
                release.check_version("v1.0.0", text)

    def test_indented_version_is_not_the_app_version(self):
        with self.assertRaises(release.ReleaseError):
            release.check_version("v1.0.0", "dependencies:\n  x:\n    version: 1.0.0\n")

    def test_the_repository_pubspec_parses(self):
        root = Path(__file__).resolve().parents[2]
        text = (root / "pubspec.yaml").read_text(encoding="utf-8")
        self.assertEqual(len(release.PUBSPEC_VERSION.findall(text)), 1)


class BuildNumber(unittest.TestCase):
    def test_three_numbers(self):
        self.assertEqual(release.build_number("449", "1", "1"), "449.1.1")
        self.assertEqual(release.build_number("0", "3", "2"), "0.3.2")

    def test_between_the_last_testflight_build_and_the_next(self):
        def key(number):
            return tuple(int(part) for part in number.split("."))

        number = release.build_number("449", "7", "3")
        self.assertGreater(key(number), key("449"))
        self.assertLess(key(number), key("450"))
        self.assertGreater(key(release.build_number("449", "7", "4")), key(number))
        self.assertGreater(key(release.build_number("449", "8", "1")), key(number))

    def test_malformed_values_refused(self):
        for values in (("", "1", "1"), ("-1", "1", "1"), ("01", "1", "1"), ("449", "0", "1"),
                       ("449", "1", "0"), ("449", "1.1", "1"), ("449", "x", "1"), ("449", "1", "")):
            with self.subTest(values=values), self.assertRaises(release.ReleaseError):
                release.build_number(*values)


class Notes(unittest.TestCase):
    CHANGELOG = (
        "# Changelog\n\n"
        "## [1.1.0] - 2027-02-01\n\n- Later.\n\n"
        "## 1.0.0 (2027-01-10)\n\n### Added\n\n- First release.\n- Second line.\n\n"
        "## v0.9.0\n\n- Beta.\n"
    )

    def test_section_of_the_version(self):
        self.assertEqual(release.notes("1.0.0", self.CHANGELOG), "### Added\n\n- First release.\n- Second line.\n")
        self.assertEqual(release.notes("1.1.0", self.CHANGELOG), "- Later.\n")
        self.assertEqual(release.notes("0.9.0", self.CHANGELOG), "- Beta.\n")

    def test_missing_or_empty_section_refused(self):
        with self.assertRaises(release.ReleaseError):
            release.notes("2.0.0", self.CHANGELOG)
        with self.assertRaises(release.ReleaseError):
            release.notes("1.0.0", "## 1.0.0\n\n## 0.9.0\n- x\n")

    def test_prefix_of_another_version_is_not_a_match(self):
        with self.assertRaises(release.ReleaseError):
            release.notes("1.0.0", "## 1.0.0.1\n\n- no\n## 11.0.0\n- no\n")

    def test_no_changelog_exits_3(self):
        with tempfile.TemporaryDirectory() as folder:
            with contextlib.redirect_stderr(io.StringIO()):
                code = release.main(["notes", "1.0.0", str(Path(folder) / "CHANGELOG.md")])
        self.assertEqual(code, release.NO_CHANGELOG)


class CommandLine(unittest.TestCase):
    def run_main(self, argv):
        out = io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(io.StringIO()):
            code = release.main(argv)
        return code, out.getvalue()

    def test_version_command(self):
        with tempfile.TemporaryDirectory() as folder:
            pubspec = Path(folder) / "pubspec.yaml"
            pubspec.write_text(PUBSPEC, encoding="utf-8")
            self.assertEqual(self.run_main(["version", "v1.0.0", str(pubspec)]), (0, "1.0.0\n"))
            code, out = self.run_main(["version", "v1.0.1", str(pubspec)])
            self.assertEqual(code, 1)
            self.assertTrue(out.startswith("::error::"))

    def test_build_number_command(self):
        self.assertEqual(self.run_main(["build-number", "449", "2", "1"]), (0, "449.2.1\n"))
        self.assertEqual(self.run_main(["build-number", "449", "0", "1"])[0], 1)

    def test_usage(self):
        self.assertEqual(self.run_main([])[0], 2)
        self.assertEqual(self.run_main(["release"])[0], 2)


if __name__ == "__main__":
    unittest.main(verbosity=2)
