#!/usr/bin/env python3
"""Tests for the version scheme (python3 scripts/test_version.py). The same in every app."""
import json
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import version  # noqa: E402

PROJECT_YML = 'settings:\n  base:\n    MARKETING_VERSION: "2.1"\n    CURRENT_PROJECT_VERSION: "3"\ninfo:\n  CFBundleVersion: "$(CURRENT_PROJECT_VERSION)"\n'
PBXPROJ = "\t\t\t\tCURRENT_PROJECT_VERSION = 3;\n\t\t\t\tMARKETING_VERSION = 2.1;\n\t\t\t\tCURRENT_PROJECT_VERSION = 3;\n\t\t\t\tMARKETING_VERSION = 2.1;\n"
GRADLE = 'val appVersion = "2.1"\nval appBuild = 3\nval appCode = 2010300\nval appInternal = 0\n'


class VersionSchemeTests(unittest.TestCase):
    def test_android_code_follows_version_build_and_internal(self):
        self.assertEqual(version.android_code("3.0", 0), 3000000)
        self.assertEqual(version.android_code("3.1", 4), 3010400)
        self.assertEqual(version.android_code("3.1", 4, 1), 3010401)

    def test_android_code_always_goes_up(self):
        order = [("3.0", 1, 0), ("3.0", 1, 1), ("3.0", 1, 2), ("3.0", 2, 0), ("3.1", 1, 0), ("4.0", 1, 0)]
        codes = [version.android_code(v, b, i) for v, b, i in order]
        self.assertEqual(codes, sorted(codes))
        self.assertEqual(len(set(codes)), len(codes))
        self.assertGreater(version.android_code("0.1", 1), 99, "above any plain counter from before the scheme")

    def test_a_third_number_from_before_the_scheme_still_goes_up(self):
        self.assertEqual(version.android_code("2.1.1", 8), 2010800)
        self.assertGreater(version.android_code("2.2", 1), version.android_code("2.1.1", 8))

    def test_labels_and_build_text(self):
        self.assertEqual(version.build_text(4), "4")
        self.assertEqual(version.build_text(4, 1), "4.1")
        self.assertEqual(version.label("3.1", 4), "3.1 (4)")
        self.assertEqual(version.label("3.1", 4, 1), "3.1 (4.1)")
        self.assertEqual(version.android_name("3.1", 4, 1), "3.1 (4.1)")

    def test_digits_must_stay_small(self):
        with self.assertRaises(ValueError):
            version.android_code("3.1", 100)

    def test_a_new_version_has_two_numbers(self):
        self.assertEqual(version.valid_version("2.2"), "2.2")
        with self.assertRaises(SystemExit):
            version.valid_version("2.1.1")

    def test_tags_name_the_layer(self):
        self.assertEqual(version.tag_name("test", "2.2", 2), "test/2.2-2")
        self.assertEqual(version.parse_tag("productie/2.1-3"), ("productie", "2.1", 3))
        self.assertIsNone(version.parse_tag("v2.1"))

    def test_newest_tag_compares_numbers_not_text(self):
        names = ["productie/2.9-4", "productie/2.10-1", "test/3.0-1", "v1.0", "productie/2.10-2"]
        self.assertEqual(version.newest(names, "productie"), ("2.10", 2))
        self.assertEqual(version.newest(names, "test"), ("3.0", 1))
        self.assertIsNone(version.newest(["v1.0"], "productie"))

    def test_a_tag_points_at_the_uploaded_commit(self):
        current = ("2.2", 2)
        self.assertEqual(version.tag_plan(False, None, None, [], current), ("test/2.2-2", "HEAD"))
        self.assertEqual(version.tag_plan(True, None, None, ["test/2.2-2"], current), ("productie/2.2-2", "test/2.2-2"))
        self.assertEqual(version.tag_plan(True, None, None, [], current), ("productie/2.2-2", "HEAD"))
        # Approved after the next round began: the test tag still knows the commit
        self.assertEqual(version.tag_plan(True, ("2.1", 3), None, ["test/2.1-3"], current), ("productie/2.1-3", "test/2.1-3"))
        self.assertEqual(version.tag_plan(True, ("2.1", 3), "abc123", [], current), ("productie/2.1-3", "abc123"))

    def test_a_tag_for_an_earlier_build_needs_its_commit(self):
        with self.assertRaises(SystemExit):
            version.tag_plan(True, ("2.1", 3), None, [], ("2.2", 2))
        with self.assertRaises(SystemExit):
            version.tag_plan(False, ("2.1", 3), None, [], ("2.2", 2))
        with self.assertRaises(SystemExit):
            version.tag_plan(False, None, None, [], ("2.2", 0))

    def test_project_files_agree(self):
        self.assertEqual(version.problems(), [])


class ProjectFileTests(unittest.TestCase):
    """Reads and writes a copy of the three kinds of files, not the real project."""

    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.saved = (version.ROOT, version.CONFIG, version.COUNTER)
        version.ROOT = self.folder.name
        version.CONFIG = os.path.join(self.folder.name, "version.json")
        version.COUNTER = os.path.join(self.folder.name, ".internal-build")
        files = {"project.yml": PROJECT_YML, "project.pbxproj": PBXPROJ, "build.gradle.kts": GRADLE}
        for name, text in files.items():
            with open(os.path.join(self.folder.name, name), "w") as handle:
                handle.write(text)
        self.configure({"ios": ["project.yml", "project.pbxproj"], "gradle": "build.gradle.kts", "prefix": "app"})

    def tearDown(self):
        version.ROOT, version.CONFIG, version.COUNTER = self.saved
        self.folder.cleanup()

    def configure(self, settings):
        with open(version.CONFIG, "w") as handle:
            json.dump(settings, handle)

    def read(self, name):
        with open(os.path.join(self.folder.name, name)) as handle:
            return handle.read()

    def test_reads_both_ios_files_and_gradle(self):
        self.assertEqual(version.read_ios(), ("2.1", 3))
        self.assertEqual(version.read_android(), ("2.1", 3, 2010300))
        self.assertEqual(version.problems(), [])

    def test_write_updates_every_file_and_leaves_references_alone(self):
        version.write("2.2", 1)
        self.assertEqual(version.read_ios(), ("2.2", 1))
        self.assertEqual(version.read_android(), ("2.2", 1, 2020100))
        self.assertIn('MARKETING_VERSION: "2.2"', self.read("project.yml"))
        self.assertIn('CFBundleVersion: "$(CURRENT_PROJECT_VERSION)"', self.read("project.yml"))
        self.assertEqual(self.read("project.pbxproj").count("CURRENT_PROJECT_VERSION = 1;"), 2)

    def test_files_that_disagree_are_reported(self):
        with open(os.path.join(self.folder.name, "build.gradle.kts"), "w") as handle:
            handle.write(GRADLE.replace("appBuild = 3", "appBuild = 4"))
        self.assertEqual(len(version.problems()), 2, "the build and the versionCode that follows from it")
        with open(os.path.join(self.folder.name, "project.pbxproj"), "w") as handle:
            handle.write(PBXPROJ.replace("= 3;", "= 2;", 1))
        with self.assertRaises(SystemExit):
            version.read_ios()

    def test_local_counter_counts_after_one_upload_and_starts_over_after_the_next(self):
        self.assertEqual(version.current_internal("2.1", 3), 0)
        self.assertEqual(version.new_internal("2.1", 3), 1)
        self.assertEqual(version.new_internal("2.1", 3), 2)
        self.assertEqual(version.current_internal("2.1", 4), 0, "a counter of an earlier upload does not count")
        version.write("2.1", 4)
        self.assertFalse(os.path.exists(version.COUNTER))

    def test_an_app_without_android_only_has_ios_numbers(self):
        self.configure({"ios": ["project.yml"]})
        self.assertIsNone(version.read_android())
        self.assertEqual(version.problems(), [])
        version.write("2.2", 1)
        self.assertEqual(version.read_ios(), ("2.2", 1))
        self.assertIn("appBuild = 3", self.read("build.gradle.kts"))


if __name__ == "__main__":
    unittest.main()
