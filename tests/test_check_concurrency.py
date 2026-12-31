"""Protect exact reusable validation when coalescing ordinary CI runs."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[1]
CHECK = (ROOT / ".github/workflows/check.yml").read_text()
UPDATE = (ROOT / ".github/workflows/update.yml").read_text()
ORDINARY = "inputs.ref == '' && github.run_attempt == '1' && (github.event_name == 'push' || github.event_name == 'pull_request')"


class CheckConcurrency(unittest.TestCase):
    def test_only_ordinary_checks_share_ref_groups(self):
        # The same-ref human push or PR uses the event+ref group. Reusable
        # exact-ref, reruns and manual checks use a unique run+attempt group, even
        # when the caller's event/ref would match an ordinary check.
        self.assertIn(
            "  group: nixvim-validate-${{ " + ORDINARY
            + " && format('{0}-{1}', github.event_name, github.ref)"
            + " || format('run-{0}-{1}', github.run_id, github.run_attempt) }}",
            CHECK,
        )
        self.assertIn("  cancel-in-progress: ${{ " + ORDINARY + " }}", CHECK)

    def test_reusable_update_forwards_exact_candidate(self):
        self.assertRegex(
            UPDATE,
            r"uses: \./\.github/workflows/check\.yml\s+with:\s+"
            r"ref: \$\{\{ needs\.update-lockfile\.outputs\.head_sha \}\}",
        )
        self.assertIn("if: inputs.ref != ''", CHECK)
        self.assertIn("Record validated native commit", CHECK)
        self.assertIn("Upload native validation", CHECK)

    def test_documentation_exclusions_unchanged(self):
        for event in ("push", "pull_request"):
            block = re.search(rf"^  {event}:\n((?:^    .*\n)+)", CHECK, re.M)
            self.assertIsNotNone(block)
            ignored = block.group(1).split("    paths-ignore:\n", 1)[1]
            self.assertEqual(
                re.findall(r"^      - (.*)$", ignored, re.M),
                ["README.md", "AGENTS.md", ".github/README.md", '"docs/**"'],
            )


if __name__ == "__main__":
    unittest.main()
