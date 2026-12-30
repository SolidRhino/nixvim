"""Offline regression fixtures for the macOS retry selector."""
import datetime as dt
import importlib.util
from pathlib import Path
import unittest

spec = importlib.util.spec_from_file_location(
    "retry_macos", Path(__file__).parents[1] / ".github/scripts/retry-macos.py")
retry = importlib.util.module_from_spec(spec)
spec.loader.exec_module(retry)

REPO = "SolidRhino/nixvim"
MAIN = "a" * 40
HEAD = "b" * 40
NOW = dt.datetime(2026, 12, 29, 10, tzinfo=dt.timezone.utc)
CAPACITY = ["The job was not acquired by runner"]
BUILD = ["Verify native runner system", "Build wrapped Neovim", "Run headless smoke test"]


def job(name, id_, conclusion="success", *, steps=(), runner=1, attempt=1):
    return dict(name=name, id=id_, status="completed", conclusion=conclusion,
                run_attempt=attempt, runner_id=runner,
                check_run_url=f"https://api.github.com/repos/{REPO}/check-runs/{id_}",
                steps=[dict(name=s, conclusion="success") for s in steps])


def jobs(bump=True):
    prefix = "validate / " if bump else ""
    checks = [
        job(prefix + "check-flake (ubuntu-latest)", 11,
            steps=BUILD + (["Upload native validation"] if bump else [])),
        job(prefix + "check-flake (macos-15)", 12, "cancelled", runner=0),
        job(prefix + "check-flake (ubuntu-24.04-arm)", 16,
            steps=BUILD + (["Upload native validation"] if bump else [])),
    ]
    if bump:
        checks += [job("prepare", 15), job("update-lockfile", 13), job("merge", 14, "skipped")]
    return checks


def run(**kwargs):
    return dict(id=100, status="completed", conclusion="failure", run_attempt=1,
                head_branch="main", head_sha=MAIN, head_repository={"full_name": REPO},
                event="schedule", created_at="2026-12-29T08:00:00Z",
                updated_at="2026-12-29T09:00:00Z", **{}) | kwargs


def pr(**kwargs):
    return dict(state="open", head={"sha": HEAD, "ref": "update_flake_lock_action",
                                   "repo": {"full_name": REPO}},
                base={"ref": "main", "sha": MAIN},
                user={"login": "github-actions[bot]"}) | kwargs


class Classification(unittest.TestCase):
    def classify(self, data, evidence=CAPACITY, *, bump=True):
        return retry.capacity_job(data, lambda _: evidence, bump=bump)

    def test_capacity(self):
        self.assertEqual(self.classify(jobs()), 12)

    def test_read_only_preparation_required_when_present(self):
        data = jobs()
        self.assertEqual(self.classify(data), 12)
        next(j for j in data if j["name"] == "prepare")["conclusion"] = "failure"
        self.assertIsNone(self.classify(data))
        self.assertIsNone(self.classify([j for j in data if j["name"] != "prepare"]))

    def test_normal_check(self):
        self.assertEqual(self.classify(jobs(False), bump=False), 12)

    def test_manual_unknown_and_both(self):
        for annotations in ([], ["Cancelled by SolidRhino"], CAPACITY + ["Manually cancelled"]):
            self.assertIsNone(self.classify(jobs(), annotations))

    def test_real_failure(self):
        data = jobs()
        data[1]["conclusion"] = "failure"
        self.assertIsNone(self.classify(data))

    def test_allocated_runner_or_started_step(self):
        data = jobs()
        data[1]["runner_id"] = 1
        self.assertIsNone(self.classify(data))
        data = jobs()
        data[1]["steps"] = [dict(name="Setup", conclusion="cancelled")]
        self.assertIsNone(self.classify(data))

    def test_other_job_failed_or_missing_native_evidence(self):
        for index in (0, 2):  # Both Linux architectures must pass.
            with self.subTest(index=index):
                data = jobs()
                data[index]["conclusion"] = "failure"
                self.assertIsNone(self.classify(data))
                for step in BUILD + ["Upload native validation"]:
                    data = jobs()
                    data[index]["steps"] = [
                        s for s in data[index]["steps"] if s["name"] != step]
                    self.assertIsNone(self.classify(data))

    def test_legacy_or_incomplete_linux_matrix_is_not_retried(self):
        for bump in (True, False):
            with self.subTest(bump=bump):
                self.assertIsNone(self.classify(
                    [j for j in jobs(bump) if "ubuntu-24.04-arm" not in j["name"]],
                    bump=bump))

    def test_partial_retry_uses_last_job_for_each_platform(self):
        data = jobs()
        data.append(job(data[1]["name"], 20, "cancelled", runner=0, attempt=2))
        self.assertEqual(self.classify(data), 20)
        data.append(job(data[1]["name"], 21, "success", steps=BUILD, attempt=3))
        self.assertIsNone(self.classify(data))

    def test_false_green_aggregate_missing_mac_artifact(self):
        data = jobs()
        data[-1] = job("merge", 14, "failure", steps=["Download Linux validation",
                                                     "Download ARM64 Linux validation"])
        data[-1]["steps"] += [dict(name="Download macOS validation", conclusion="failure"),
                            dict(name="Merge only the tested commit", conclusion="skipped")]
        self.assertEqual(self.classify(data), 12)
        # Missing ARM64 Linux evidence is not a macOS-only failure.
        arm_download = data[-1]["steps"].pop(1)
        self.assertIsNone(self.classify(data))
        data[-1]["steps"].insert(1, arm_download)
        data[-1]["steps"][-1]["conclusion"] = "failure"
        self.assertIsNone(self.classify(data))


class Selection(unittest.TestCase):
    def run_selector(self, *, update_runs=None, check_runs=None, current_pr=None, records=None,
                     now=NOW, evidence=CAPACITY, check_jobs=None):
        update_runs = [run()] if update_runs is None else update_runs
        check_runs = check_runs or []
        records = {"number": 41, "sha": HEAD, "base": MAIN, "tree": "d" * 40} if records is None else records

        def query(path, paginated=False):
            if path.endswith("git/ref/heads/main"):
                return {"object": {"sha": MAIN}}
            if "/workflows/update.yml/" in path:
                return {"workflow_runs": update_runs}
            if "/workflows/check.yml/" in path:
                return {"workflow_runs": check_runs}
            if "/jobs?" in path:
                return [{"jobs": jobs() if check_jobs is None else check_jobs}]
            if "/annotations?" in path:
                return [[{"message": e} for e in evidence]]
            if path.endswith("/pulls/41"):
                return pr() if current_pr is None else current_pr
            raise AssertionError(path)

        return retry.select(REPO, query, lambda *_: records, now)

    def test_exact_hour_and_current_candidate(self):
        self.assertEqual(self.run_selector()["job_id"], 12)
        self.assertIsNone(self.run_selector(now=NOW - dt.timedelta(seconds=1)))

    def test_stale_or_closed_candidate(self):
        self.assertIsNone(self.run_selector(current_pr=pr(state="closed")))
        self.assertIsNone(self.run_selector(records={"number": 41, "sha": "c" * 40}))
        self.assertIsNone(self.run_selector(update_runs=[run(head_sha="c" * 40)]))

    def test_stale_and_legacy_candidate_records(self):
        for record in ({"number": 41, "sha": HEAD},
                       {"number": 41, "sha": HEAD, "base": "e" * 40, "tree": "d" * 40},
                       {"number": 41, "sha": HEAD, "base": MAIN, "tree": "invalid"}):
            self.assertIsNone(self.run_selector(records=record))

    def test_active_or_newer_run_blocks_retry(self):
        self.assertIsNone(self.run_selector(update_runs=[run(), run(
            id=101, status="queued", created_at="2026-12-29T09:20:00Z")]))
        self.assertIsNone(self.run_selector(update_runs=[run(), run(
            id=101, conclusion="success", created_at="2026-12-29T09:20:00Z")]))

    def test_retry_limit(self):
        self.assertIsNone(self.run_selector(update_runs=[run(run_attempt=4)]))

    def test_main_check_current(self):
        found = self.run_selector(update_runs=[], check_runs=[run(event="push")],
                                  check_jobs=jobs(False))
        self.assertEqual(found["pr_number"], 0)

    def test_same_repo_pr_and_stale_base(self):
        candidate = run(event="pull_request", head_branch="feature", head_sha=HEAD,
                        pull_requests=[dict(number=41, head={"sha": HEAD}, base={"sha": MAIN})])
        found = self.run_selector(update_runs=[], check_runs=[candidate], check_jobs=jobs(False))
        self.assertEqual(found["pr_sha"], HEAD)
        candidate["pull_requests"][0]["base"]["sha"] = "c" * 40
        self.assertIsNone(self.run_selector(update_runs=[], check_runs=[candidate],
                                            check_jobs=jobs(False)))

    def test_fork_skipped(self):
        self.assertIsNone(self.run_selector(update_runs=[], check_runs=[run(
            event="pull_request", head_repository={"full_name": "fork/nixvim"})],
            check_jobs=jobs(False)))


if __name__ == "__main__":
    unittest.main()
