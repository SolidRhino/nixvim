"""Retry only positively identified macOS hosted-runner acquisition failures."""
import datetime as dt
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile

CAPACITY = re.compile(r"not acquired by runner", re.I)
MANUAL = re.compile(r"cancel(?:l)?ed by|manually cancel", re.I)
SHA = re.compile(r"[0-9a-f]{40}")
MAX_ATTEMPTS = 4
WAIT = dt.timedelta(hours=1)


def api(path, *, paginated=False):
    args = ["gh", "api", path]
    if paginated:
        args += ["--paginate", "--slurp"]
    return json.loads(subprocess.check_output(args, text=True))


def latest_jobs(jobs):
    """Preserve successful jobs from earlier attempts of a partial rerun."""
    latest = {}
    seen = set()
    for job in jobs:
        name, attempt = job["name"], job["run_attempt"]
        if not isinstance(attempt, int) or attempt < 1 or (name, attempt) in seen:
            raise ValueError("Invalid or duplicate job attempt")
        seen.add((name, attempt))
        if name not in latest or attempt > latest[name]["run_attempt"]:
            latest[name] = job
    return latest


def step_succeeded(job, name):
    return any(s.get("name") == name and s.get("conclusion") == "success"
               for s in job.get("steps") or [])


def capacity_job(jobs, annotations, *, bump):
    """Return one macOS job ID only if both Linux builds and preparation passed."""
    prefix = "validate / " if bump else ""
    linux_names = (prefix + "check-flake (ubuntu-latest)",
                   prefix + "check-flake (ubuntu-24.04-arm)")
    mac_name = prefix + "check-flake (macos-15)"
    jobs = latest_jobs(jobs)
    expected = {*linux_names, mac_name}
    if bump:
        expected |= {"update-lockfile", "merge"}
        expected.add("prepare")
        if jobs.get("prepare", {}).get("conclusion") != "success":
            return None
    if set(jobs) != expected or any(j.get("status") != "completed" for j in jobs.values()):
        return None
    mac = jobs[mac_name]
    for name in linux_names:
        linux = jobs[name]
        if (linux.get("conclusion") != "success"
                or not step_succeeded(linux, "Verify native runner system")
                or not step_succeeded(linux, "Build wrapped Neovim")
                or not step_succeeded(linux, "Run headless smoke test")
                or (bump and not step_succeeded(linux, "Upload native validation"))):
            return None
    if bump:
        if jobs["update-lockfile"].get("conclusion") != "success":
            return None
        merge = jobs["merge"]
        # The aggregate result can occasionally be false-green when a runner
        # was never acquired. In that case the missing Mac artifact blocks merge.
        blocked_on_mac = (
            merge.get("conclusion") == "failure"
            and step_succeeded(merge, "Download Linux validation")
            and step_succeeded(merge, "Download ARM64 Linux validation")
            and any(s.get("name") == "Download macOS validation"
                    and s.get("conclusion") == "failure"
                    for s in merge.get("steps") or [])
            and not any(s.get("name") == "Merge only the tested commit"
                        and s.get("conclusion") not in ("skipped", None)
                        for s in merge.get("steps") or [])
        )
        if merge.get("conclusion") != "skipped" and not blocked_on_mac:
            return None
    if not (mac.get("conclusion") == "cancelled" and mac.get("runner_id") == 0
            and mac.get("steps") in (None, [])):
        return None
    check_id = str(mac.get("check_run_url") or "").rsplit("/", 1)[-1]
    if not check_id.isdecimal():
        return None
    messages = annotations(check_id)
    if any(MANUAL.search(message) for message in messages):
        return None
    if not any(CAPACITY.search(message) for message in messages):
        return None
    return mac["id"] if type(mac.get("id")) is int and mac["id"] > 0 else None


def candidate_artifact(repo, run_id):
    """The trusted update run recorded its exact PR before running checks."""
    with tempfile.TemporaryDirectory() as folder:
        subprocess.run(["gh", "run", "download", str(run_id), "--repo", repo,
                        "--name", "flake-update-candidate", "--dir", folder],
                       check=True, stdout=subprocess.DEVNULL)
        return json.loads((Path(folder) / "candidate.json").read_text())


def current_pr(repo, number, sha, main, query, *, bump=False):
    if type(number) is not int or number < 1 or not SHA.fullmatch(sha):
        return False
    pr = query(f"repos/{repo}/pulls/{number}")
    if not (pr["state"] == "open" and pr["head"]["sha"] == sha
            and pr["head"]["repo"]["full_name"] == repo
            and pr["base"]["ref"] == "main" and pr["base"]["sha"] == main):
        return False
    return not bump or (
        pr["head"]["ref"] == "update_flake_lock_action"
        and pr["user"]["login"] == "github-actions[bot]"
    )


def target(repo, run, main, bump, query, candidate):
    """Return the PR identity for the exact current target, or None if stale."""
    if (run.get("head_repository") or {}).get("full_name") != repo:
        return None
    if bump:
        if (run["event"] not in ("schedule", "workflow_dispatch")
                or run["head_branch"] != "main" or run["head_sha"] != main):
            return None
        record = candidate(repo, run["id"])
        # Do not retry legacy update workflows that could publish a squash
        # onto an untested base, or records that no longer describe main.
        if record.get("base") != main or not SHA.fullmatch(record.get("tree", "")):
            return None
        number, sha = record["number"], record["sha"]
        if current_pr(repo, number, sha, main, query, bump=True):
            return number, sha
    elif run["event"] in ("push", "workflow_dispatch"):
        if run["head_branch"] == "main" and run["head_sha"] == main:
            return 0, ""
    elif run["event"] == "pull_request":
        # Skip forks and ambiguous/missing PR metadata. Never rerun stale merge
        # refs after either the PR head or its main base has advanced.
        pulls = run.get("pull_requests") or []
        if len(pulls) == 1:
            pr = pulls[0]
            number, sha = pr["number"], pr["head"]["sha"]
            if (pr["base"]["sha"] == main and run["head_sha"] == sha
                    and current_pr(repo, number, sha, main, query)):
                return number, sha
    return None


def select(repo, query=api, candidate=candidate_artifact, now=None):
    """Select at most one recent, current, eligible workflow run."""
    now = now or dt.datetime.now(dt.timezone.utc)
    main = query(f"repos/{repo}/git/ref/heads/main")["object"]["sha"]
    if not SHA.fullmatch(main):
        raise ValueError("Invalid main SHA")
    for workflow in ("update.yml", "check.yml"):
        bump = workflow == "update.yml"
        # Only the newest run for an update group or same branch is relevant,
        # even if it is still queued/running or succeeded. Limit work per poll.
        path = f"repos/{repo}/actions/workflows/{workflow}/runs?per_page=100"
        runs = query(path)["workflow_runs"]
        seen = set()
        for run in sorted(runs, key=lambda r: (r["created_at"], r["id"]), reverse=True):
            if (run.get("head_repository") or {}).get("full_name") != repo:
                continue
            if bump and run["head_branch"] != "main":
                continue
            key = "main" if bump else run["head_branch"]
            if key in seen:
                continue
            seen.add(key)
            if (run["status"] != "completed" or run["conclusion"] != "failure"
                    or not 1 <= run["run_attempt"] < MAX_ATTEMPTS):
                continue
            finished = dt.datetime.fromisoformat(run["updated_at"].replace("Z", "+00:00"))
            if not WAIT <= now - finished <= dt.timedelta(days=6):
                continue
            try:
                pages = query(f"repos/{repo}/actions/runs/{run['id']}/jobs?filter=all&per_page=100",
                              paginated=True)
                jobs = [job for page in pages for job in page["jobs"]]

                def annotations(check_id):
                    pages = query(f"repos/{repo}/check-runs/{check_id}/annotations?per_page=100",
                                  paginated=True)
                    return [entry["message"] for page in pages for entry in page]

                job_id = capacity_job(jobs, annotations, bump=bump)
                if job_id is None:
                    continue
                identity = target(repo, run, main, bump, query, candidate)
                if identity is None:
                    continue
                number, sha = identity
                return dict(job_id=job_id, run_id=run["id"], attempt=run["run_attempt"],
                            base_sha=main, pr_number=number, pr_sha=sha)
            except (subprocess.CalledProcessError, KeyError, TypeError, ValueError, OSError) as exc:
                print(f"Skipping run {run['id']}: cannot establish eligibility: {exc}")
    return None


if __name__ == "__main__":
    result = select(os.environ["GITHUB_REPOSITORY"])
    if result:
        with open(os.environ["GITHUB_OUTPUT"], "a") as output:
            for name, value in result.items():
                print(f"{name}={value}", file=output)
        print(f"Eligible macOS capacity failure: run {result['run_id']}, job {result['job_id']}")
    else:
        print("No eligible macOS runner failures.")
