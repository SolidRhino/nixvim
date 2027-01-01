"""Exercise the actual prepare workflow without network or Nix builds."""
import os
from pathlib import Path
import re
import subprocess
import tempfile
import textwrap
import unittest

ROOT = Path(__file__).resolve().parents[1]
WORKFLOW = (ROOT / ".github/workflows/update.yml").read_text()
PREPARE = WORKFLOW.split("  update-lockfile:", 1)[0]
MARKER = "synthetic-" + "secret-marker"


class PreparePrivacy(unittest.TestCase):
    def run_prepare(self, scenario):
        with tempfile.TemporaryDirectory() as temporary:
            work = Path(temporary)
            repo = work / "repo"
            repo.mkdir()
            bin_dir = work / "bin"
            bin_dir.mkdir()
            scanner = work / "trusted-scanner"
            (scanner / "bin").mkdir(parents=True)
            out = work / "outputs"
            out.touch()

            def git(*args):
                return subprocess.check_output(
                    ["git", *args], cwd=repo, text=True, stderr=subprocess.DEVNULL
                ).strip()

            def executable(path, script):
                path.write_text("#!/usr/bin/env bash\nset -eu\n" + textwrap.dedent(script))
                path.chmod(0o755)

            git("init", "-q")
            git("config", "user.email", "fixture@example.invalid")
            git("config", "user.name", "Fixture")
            git("config", "commit.gpgsign", "false")
            git("config", "core.hooksPath", "/dev/null")
            (repo / ".github/scripts").mkdir(parents=True)
            (repo / ".github/scripts/update-refine-release.py").write_text(
                "import sys\nprint(sys.stdin.read())\n"
            )
            (repo / "flake.nix").write_text("trusted base\n")
            (repo / "flake.lock").write_text("trusted base\n")
            git("add", ".")
            git("commit", "-qm", "base")
            sha = git("rev-parse", "HEAD")
            executable(bin_dir / "gh", '''
                echo "$MARKER"
                if [[ "$SCENARIO" == select-failure ]]; then exit 1; fi
            ''')
            executable(bin_dir / "nix", '''
                case "$1" in
                    build)
                        [[ "$(cat flake.lock)" == "trusted base" ]]
                        [[ "$(cat flake.nix)" == "trusted base" ]]
                        [[ "$*" == *--no-update-lock-file* && "$*" == *--no-write-lock-file* ]]
                        [[ "$*" == *.#privacy-scan* ]]
                        printf '%s\\n' "$SCANNER"
                        ;;
                    flake)
                        echo "$MARKER" >&2
                        case "$SCENARIO" in
                            clean|scanner-failure) echo clean > flake.lock ;;
                            secret) echo "$MARKER" > flake.lock ;;
                            flake-secret) echo "$MARKER" > flake.nix ;;
                            resolution-failure) exit 1 ;;
                        esac
                        ;;
                    *) exit 2 ;;
                esac
            ''')
            executable(scanner / "bin/privacy-scan", '''
                [[ "$*" == staged ]]
                git write-tree > "$RUNNER_TEMP/scanned-tree"
                if git diff --cached --no-ext-diff --no-textconv | grep -q "$MARKER"; then
                    echo "$MARKER" >&2
                    exit 1
                fi
                [[ "$SCENARIO" != scanner-failure ]]
            ''')
            env = dict(os.environ, PATH=f"{bin_dir}:{os.environ['PATH']}",
                       GITHUB_SHA=sha, GITHUB_OUTPUT=str(out), RUNNER_TEMP=str(work),
                       SCANNER=str(scanner), SCENARIO=scenario, MARKER=MARKER)
            # Execute only real prepare run blocks (not action steps), in order.
            scripts = re.findall(r"^      run: (?:\|\n((?:^        .*\n|^\n)+)|([^\n]+))", PREPARE, re.M)
            self.assertTrue(scripts)
            logs = ""
            for block, line in scripts:
                result = subprocess.run(
                    ["bash", "-eo", "pipefail", "-c", textwrap.dedent(block or line)],
                    cwd=repo, env=env, text=True, capture_output=True,
                )
                logs += result.stdout + result.stderr
                if result.returncode:
                    break
            self.assertFalse(list(work.glob("flake-candidate.*")))
            outputs = out.read_text()
            patch = work / "candidate.patch"
            return (result.returncode, logs, outputs,
                    patch.read_text() if patch.exists() else None,
                    (work / "scanned-tree").read_text().strip()
                    if (work / "scanned-tree").exists() else None, git("write-tree"))

    def test_clean_candidate_is_scanned_before_patch(self):
        code, logs, outputs, patch, scanned, tree = self.run_prepare("clean")
        self.assertEqual(code, 0)
        self.assertEqual(scanned, tree)
        self.assertIn("changed=true", outputs)
        self.assertIn(f"tree_sha={tree}", outputs)
        self.assertIn("+clean", patch)
        self.assertNotIn(MARKER, logs)

    def test_noop_does_not_create_patch(self):
        code, logs, outputs, patch, scanned, _ = self.run_prepare("noop")
        self.assertEqual(code, 0)
        self.assertFalse(scanned)
        self.assertIn("changed=false", outputs)
        self.assertIsNone(patch)
        self.assertNotIn(MARKER, logs)

    def test_secret_in_either_staged_file_fails_without_exposure(self):
        for scenario in ("secret", "flake-secret"):
            with self.subTest(scenario=scenario):
                code, logs, outputs, patch, scanned, _ = self.run_prepare(scenario)
                self.assertNotEqual(code, 0)
                self.assertTrue(scanned)
                self.assertNotIn("changed=true", outputs)
                self.assertIsNone(patch)
                self.assertNotIn(MARKER, logs + outputs)

    def test_resolver_and_scanner_errors_fail_closed_without_exposure(self):
        for scenario in ("select-failure", "resolution-failure", "scanner-failure"):
            with self.subTest(scenario=scenario):
                code, logs, outputs, patch, _, _ = self.run_prepare(scenario)
                self.assertNotEqual(code, 0)
                self.assertNotIn("changed=true", outputs)
                self.assertIsNone(patch)
                self.assertNotIn(MARKER, logs + outputs)

    def test_upload_and_write_job_depend_on_scanned_candidate(self):
        self.assertIn("if: steps.patch.outputs.changed == 'true'", PREPARE)
        self.assertRegex(WORKFLOW, r"update-lockfile:\s+needs: prepare\s+if: needs\.prepare\.outputs\.changed == 'true'")
        self.assertNotIn("contents: write", PREPARE)
        self.assertNotIn("pull-requests: write", PREPARE)
        self.assertIn("persist-credentials: false", PREPARE)


if __name__ == "__main__":
    unittest.main()
