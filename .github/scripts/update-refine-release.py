"""Update the Refine flake input using the GitHub latest-release response on stdin."""

import json
from pathlib import Path
import re
import sys


TAG = re.compile(r"v[0-9]+\.[0-9]+\.[0-9]+")
INPUT = re.compile(
    r'(?m)^([ \t]*url = "github:refine-sh/refine\.nvim/)'
    r'v[0-9]+\.[0-9]+\.[0-9]+(";[ \t]*)$'
)


def select_release(flake: str, release: dict) -> tuple[str, str]:
    tag = release.get("tag_name")
    if release.get("draft") is not False or release.get("prerelease") is not False:
        raise ValueError("Refine release must be published and stable")
    if not isinstance(tag, str) or not TAG.fullmatch(tag):
        raise ValueError(f"Unexpected Refine release tag: {tag!r}")
    updated, count = INPUT.subn(lambda m: m[1] + tag + m[2], flake)
    if count != 1:
        raise ValueError("Expected exactly one Refine release input in flake.nix")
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
