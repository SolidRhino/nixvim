"""Update the Refine flake input using the GitHub latest-release response on stdin."""

import json
from pathlib import Path
import re
import sys


TAG = re.compile(r"v(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)")
INPUT = re.compile(
    r'(?m)^([ \t]*url = "github:refine-sh/refine\.nvim/)'
    r'([^"\r\n]*)(";[ \t]*)$'
)


def select_release(flake: str, release: dict) -> tuple[str, str]:
    tag = release.get("tag_name")
    if release.get("draft") is not False or release.get("prerelease") is not False:
        raise ValueError("Refine release must be published and stable")
    latest = TAG.fullmatch(tag) if isinstance(tag, str) else None
    if latest is None:
        raise ValueError(f"Unexpected Refine release tag: {tag!r}")
    inputs = list(INPUT.finditer(flake))
    if len(inputs) != 1:
        raise ValueError("Expected exactly one Refine release input in flake.nix")
    current = TAG.fullmatch(inputs[0][2])
    if current is None:
        raise ValueError("Current Refine release input must be a stable version tag")
    if tuple(map(int, latest.groups())) < tuple(map(int, current.groups())):
        raise ValueError("Refusing to downgrade the pinned Refine release")
    updated = INPUT.sub(lambda m: m[1] + tag + m[3], flake)
    return updated, tag


def main() -> None:
    path = Path("flake.nix")
    try:
        old = path.read_text()
        updated, tag = select_release(old, json.load(sys.stdin))
    except (OSError, ValueError, AttributeError) as error:
        raise SystemExit(f"Cannot select Refine release: {error}") from error
    if updated != old:
        path.write_text(updated)
    print(f"Refine release: {tag}")


if __name__ == "__main__":
    main()
