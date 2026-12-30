"""Integration tests against a local bare remote; no GitHub credentials needed."""
import importlib.util
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location(
    "publish_update", Path(__file__).parents[1] / ".github/scripts/publish-update.py")
update = importlib.util.module_from_spec(spec)
spec.loader.exec_module(update)


class Publication(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        cwd = os.getcwd()
        self.addCleanup(os.chdir, cwd)
        self.root = Path(folder.name)
        os.chdir(folder.name)
        self.git("init", "--bare", "remote.git")
        self.git("init", "-b", "main", "work")
        os.chdir("work")
        self.git("config", "user.name", "Test")
        self.git("config", "user.email", "test@example.invalid")
        self.git("config", "commit.gpgsign", "false")
        self.git("remote", "add", "origin", "../remote.git")
        self.base = self.commit("first")
        self.git("push", "origin", "main")
        self.git("switch", "-c", update.BRANCH)
        self.head = self.commit("candidate")
        self.tree = self.git("rev-parse", "HEAD^{tree}")
        self.git("push", "origin", update.BRANCH)
        self.validation = self.root / "validation"
        for platform in ("linux", "linux-arm64", "macos"):
            p = self.validation / platform
            p.mkdir(parents=True)
            (p / "validated-sha").write_text(self.head + "\n")

    def git(self, *args):
        return subprocess.check_output(["git", *args], text=True,
                                       stderr=subprocess.DEVNULL).strip()

    def commit(self, contents):
        Path("flake.lock").write_text(contents)
        self.git("add", "flake.lock")
        self.git("commit", "-m", contents)
        return self.git("rev-parse", "HEAD")

    def publish(self):
        update.publish(self.base, self.head, self.tree, self.validation)

    def test_exact_commit_published_and_branch_deleted(self):
        self.publish()
        self.assertEqual(update.remote_refs(), {update.BASE_REF: self.head})

    def test_base_changed(self):
        self.git("switch", "main")
        new = self.commit("other change")
        self.git("push", "origin", "main")
        with self.assertRaisesRegex(ValueError, "Remote base"):
            self.publish()
        self.assertEqual(update.remote_refs()[update.BASE_REF], new)

    def test_head_changed(self):
        new = self.commit("new candidate")
        self.git("push", "origin", update.BRANCH)
        with self.assertRaisesRegex(ValueError, "Remote base"):
            self.publish()
        self.assertEqual(update.remote_refs()[update.HEAD_REF], new)

    def test_wrong_parent_and_tree(self):
        with self.assertRaisesRegex(ValueError, "single commit"):
            update.check_commit(self.head, self.head, self.tree)
        with self.assertRaisesRegex(ValueError, "tree"):
            update.check_commit(self.base, self.head, "0" * 40)

    def test_missing_or_stale_native_evidence(self):
        for platform in ("linux", "linux-arm64", "macos"):
            evidence = self.validation / platform / "validated-sha"
            with self.subTest(platform=platform, problem="missing"):
                evidence.unlink()
                with self.assertRaisesRegex(ValueError, f"{platform} validation is missing"):
                    self.publish()
                self.assertEqual(update.remote_refs(),
                                 {update.BASE_REF: self.base, update.HEAD_REF: self.head})
            with self.subTest(platform=platform, problem="stale"):
                evidence.write_text(self.base)
                with self.assertRaisesRegex(ValueError, f"{platform} validation is stale"):
                    self.publish()
                self.assertEqual(update.remote_refs(),
                                 {update.BASE_REF: self.base, update.HEAD_REF: self.head})
            evidence.write_text(self.head + "\n")

    def test_base_race_after_ref_check(self):
        self.git("switch", "main")
        new = self.commit("other change")
        # Simulate another push after the final check, before the atomic push.
        original = update.git
        def race(*args):
            if args[0] == "push":
                self.git("push", "origin", "main")
            return original(*args)
        with patch.object(update, "git", side_effect=race):
            with self.assertRaises(subprocess.CalledProcessError):
                self.publish()
        self.assertEqual(update.remote_refs(),
                         {update.BASE_REF: new, update.HEAD_REF: self.head})

    def test_branch_race_after_ref_check(self):
        new = self.commit("newer update")
        original = update.git
        def race(*args):
            if args[0] == "push":
                self.git("push", "origin", update.BRANCH)
            return original(*args)
        with patch.object(update, "git", side_effect=race):
            with self.assertRaises(subprocess.CalledProcessError):
                self.publish()
        self.assertEqual(update.remote_refs(),
                         {update.BASE_REF: self.base, update.HEAD_REF: new})

    def test_server_without_atomic_support_fails_closed(self):
        self.git("--git-dir=../remote.git", "config", "receive.advertiseAtomic", "false")
        with self.assertRaises(subprocess.CalledProcessError):
            self.publish()
        self.assertEqual(update.remote_refs(),
                         {update.BASE_REF: self.base, update.HEAD_REF: self.head})

    def test_wrong_pr_identity(self):
        repo = "SolidRhino/nixvim"
        pr = dict(number=123, state="open", user={"login": "github-actions[bot]"},
                  base={"repo": {"full_name": repo}, "ref": "main", "sha": self.base},
                  head={"repo": {"full_name": repo}, "ref": update.BRANCH,
                        "sha": self.head})
        update.check_pr(pr, repo, 123, self.base, self.head)
        for override in ({"state": "closed"}, {"number": 124},
                         {"user": {"login": "somebody"}},
                         {"head": pr["head"] | {"repo": {"full_name": "fork/repo"}}},
                         {"head": pr["head"] | {"sha": "0" * 40}}):
            with self.assertRaises(ValueError):
                update.check_pr(pr | override, repo, 123, self.base, self.head)


if __name__ == "__main__":
    unittest.main()
