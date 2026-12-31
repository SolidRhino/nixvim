"""The updater must only select published stable Refine releases."""

import json
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / ".github/scripts/update-refine-release.py"
FLAKE = '  url = "github:refine-sh/refine.nvim/v1.2.0";\n'


class RefineReleaseTest(unittest.TestCase):
    def run_update(self, release, original=FLAKE):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "flake.nix"
            path.write_text(original)
            result = subprocess.run(
                [sys.executable, str(SCRIPT)],
                input=json.dumps(release),
                cwd=directory,
                text=True,
                capture_output=True,
            )
            return result, path.read_text()

    def test_repository_pin_matches_lock(self):
        tags = re.findall(
            r'url = "github:refine-sh/refine\.nvim/(v[0-9]+\.[0-9]+\.[0-9]+)";',
            (ROOT / "flake.nix").read_text(),
        )
        self.assertEqual(len(tags), 1)
        lock = json.loads((ROOT / "flake.lock").read_text())
        node = lock["nodes"][lock["nodes"][lock["root"]]["inputs"]["refine"]]
        self.assertFalse(node["flake"])
        self.assertEqual(node["original"]["ref"], tags[0])
        self.assertEqual(node["locked"]["owner"], "refine-sh")
        self.assertEqual(node["locked"]["repo"], "refine.nvim")
        self.assertRegex(node["locked"]["rev"], r"^[0-9a-f]{40}$")

    def test_new_stable_release(self):
        result, updated = self.run_update(
            {"tag_name": "v1.3.0", "draft": False, "prerelease": False}
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(updated, FLAKE.replace("v1.2.0", "v1.3.0"))

    def test_same_version(self):
        result, updated = self.run_update(
            {"tag_name": "v1.2.0", "draft": False, "prerelease": False}
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(updated, FLAKE)

    def test_reject_older_stable_version(self):
        for tag in ("v1.1.9", "v0.99.99"):
            with self.subTest(tag=tag):
                result, updated = self.run_update(
                    {"tag_name": tag, "draft": False, "prerelease": False}
                )
                self.assertNotEqual(result.returncode, 0)
                self.assertEqual(updated, FLAKE)

    def test_compare_numeric_components_not_text(self):
        current = FLAKE.replace("v1.2.0", "v1.9.9")
        release = {"tag_name": "v1.10.0", "draft": False, "prerelease": False}
        result, updated = self.run_update(release, current)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(updated, current.replace("v1.9.9", "v1.10.0"))
        result, unchanged = self.run_update(
            {**release, "tag_name": "v1.9.9"}, updated
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(unchanged, updated)

    def test_reject_invalid_current_or_duplicate_ref(self):
        release = {"tag_name": "v1.3.0", "draft": False, "prerelease": False}
        for original in (
            FLAKE.replace("v1.2.0", "v01.2.0"),
            FLAKE + FLAKE.replace("v1.2.0", "main"),
        ):
            with self.subTest(original=original):
                result, updated = self.run_update(release, original)
                self.assertNotEqual(result.returncode, 0)
                self.assertEqual(updated, original)

    def test_reject_noncanonical_release(self):
        result, updated = self.run_update(
            {"tag_name": "v01.3.0", "draft": False, "prerelease": False}
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(updated, FLAKE)

    def test_reject_unpublished_or_branch(self):
        for release in (
            {"tag_name": "v1.3.0", "draft": True, "prerelease": False},
            {"tag_name": "v1.3.0-rc.1", "draft": False, "prerelease": True},
            {"tag_name": "main", "draft": False, "prerelease": False},
            {"tag_name": "v1.3.0-rc.1", "draft": False, "prerelease": False},
            {"message": "Not Found"},
        ):
            with self.subTest(release=release):
                result, updated = self.run_update(release)
                self.assertNotEqual(result.returncode, 0)
                self.assertEqual(updated, FLAKE)

    def test_reject_missing_or_duplicate_input(self):
        release = {"tag_name": "v1.3.0", "draft": False, "prerelease": False}
        for original in ("", FLAKE + FLAKE):
            with self.subTest(original=original):
                result, updated = self.run_update(release, original)
                self.assertNotEqual(result.returncode, 0)
                self.assertEqual(updated, original)


if __name__ == "__main__":
    unittest.main()
