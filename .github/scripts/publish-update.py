"""Publish only the single, natively validated lock-update commit."""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess

BRANCH = "update_flake_lock_action"
BASE_REF = "refs/heads/main"
HEAD_REF = f"refs/heads/{BRANCH}"
SHA = re.compile(r"[a-f0-9]{40}")
ALLOWED = {"flake.nix", "flake.lock"}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def git(*args):
    return subprocess.check_output(["git", *args], text=True).strip()


def remote_refs():
    return dict((ref, sha) for sha, ref in
                (line.split() for line in git("ls-remote", "--refs", "origin",
                                               BASE_REF, HEAD_REF).splitlines()))


def check_pr(pr, repo, number, base, head):
    require(pr.get("number") == number and pr.get("state") == "open",
            "Update pull request is not open")
    require(pr["user"]["login"] == "github-actions[bot]", "Unexpected PR author")
    for identity, ref, sha in ((pr["base"], "main", base),
                               (pr["head"], BRANCH, head)):
        require((identity.get("repo") or {}).get("full_name") == repo
                and identity.get("ref") == ref and identity.get("sha") == sha,
                "Update pull request changed")


def check_commit(base, head, tree):
    require(all(SHA.fullmatch(value) for value in (base, head, tree)),
            "Invalid candidate commit identity")
    require(git("rev-list", "--parents", "-n", "1", head).split() == [head, base],
            "Candidate is not a single commit on the captured base")
    require(git("rev-parse", f"{head}^{{tree}}") == tree,
            "Candidate tree differs from prepared tree")
    changed = set(git("diff", "--name-only", "--no-renames", base, head).splitlines())
    require(changed and changed <= ALLOWED, "Candidate changes unexpected files")


def check_refs(base, head):
    refs = remote_refs()
    require(refs.get(BASE_REF) == base and refs.get(HEAD_REF) == head,
            "Remote base or update branch changed")


def publish(base, head, tree, validation):
    for platform in ("linux", "linux-arm64", "macos"):
        evidence = validation / platform / "validated-sha"
        require(evidence.is_file(), f"{platform} validation is missing")
        require(evidence.read_text().strip() == head,
                f"{platform} validation is stale")
    check_commit(base, head, tree)
    check_refs(base, head)
    # Main must prohibit forced updates and deletion. Its exact sole-parent
    # check plus non-force push rejects concurrent forward movement. The only
    # lease is on deletion of the bot branch.
    # Atomicity ensures neither ref is changed if either update is rejected.
    git("push", "--atomic", f"--force-with-lease={HEAD_REF}:{head}",
        "origin", f"{head}:{BASE_REF}", f":{HEAD_REF}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("capture", "publish"))
    args = parser.parse_args()
    base, tree = os.environ["BASE_SHA"], os.environ["TREE_SHA"]
    repo, number = os.environ["GITHUB_REPOSITORY"], int(os.environ["PR_NUMBER"])
    pr = json.loads(subprocess.check_output(
        ["gh", "api", f"repos/{repo}/pulls/{number}"], text=True))
    head = pr["head"]["sha"]
    require(SHA.fullmatch(head), "Invalid PR head")
    if args.mode == "publish":
        require(head == os.environ["HEAD_SHA"], "PR head changed after validation")
    check_pr(pr, repo, number, base, head)
    git("fetch", "--no-tags", "origin", BASE_REF, HEAD_REF)
    check_commit(base, head, tree)
    check_refs(base, head)
    if args.mode == "capture":
        with open(os.environ["GITHUB_OUTPUT"], "a") as out:
            out.write(f"sha={head}\n")
        (Path(os.environ["RUNNER_TEMP"]) / "candidate.json").write_text(
            json.dumps({"number": number, "sha": head, "base": base, "tree": tree}))
    else:
        publish(base, head, tree, Path(os.environ["RUNNER_TEMP"]) / "validation")


if __name__ == "__main__":
    main()
