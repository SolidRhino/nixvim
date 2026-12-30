# Agent instructions

## Scope

- Use English for code, documentation, commit messages and UI text. Keep changes focused; preserve working behavior and prefer declarative Nix over duplicate scripts or runtime installation.
- The default package supports `aarch64-darwin`, `aarch64-linux` and `x86_64-linux`. Preserve support for all three and use the pinned flake inputs; do not silently update or rewrite `flake.lock`.
- Start with [README.md](README.md) and [config/default.nix](config/default.nix). Place editor options in `config/sets.nix`, mappings in the existing modules, highlights in `config/highlight.nix`, and imports in the appropriate module. Avoid duplicate plugin functions and hardcoded theme colors.
- Preserve project-local tool precedence, the single Conform formatting entry point, optional AI (off by default), and conditional macOS-only Refine runtime loading. Keep credentials and personal information out of this public repository.

## Validation

- Documentation only: check links, accuracy, formatting and `git diff --check`; no local Nix build is needed.
- Nix changes: run `nix fmt` and `nix flake check --all-systems --no-build --no-update-lock-file`. Run `nix flake check --no-update-lock-file` natively where available.
- Workflow/script changes: run `python3 -B -m unittest discover -s tests -p 'test_*.py'`. Validate the actual workflow paths and permissions.
- Editor or dependency changes: build `nix build .#default --no-update-lock-file` and run the actual wrapped editor with `tests/smoke.lua` using isolated HOME and XDG directories (see README). Add focused runtime assertions for changed behavior; never launch or modify the real user's editor profile. CI tests both the absent and fixture-present Refine paths; do not claim a native absent-app test on a Mac with Refine installed.
- Report what passed, what was not tested, and why. Prefer small local checks before waiting for Actions; do not bypass required CI or merge without approval.

## Update and CI invariants

- Keep Actions pinned to full commit SHAs with version comments. Dependabot owns Action updates; the daily update workflow owns flake inputs, including stable tagged Refine releases.
- Preserve the native runner matrix and stable job names used by `.github/scripts/retry-macos.py`. Keep prepare/validation jobs read-only, with write access only where necessary. Automatic publication requires matching base, exact PR head/tree, single parent and successful native evidence for all three platforms. Publish via atomic non-force fast-forward with conditional branch deletion; never fall back to an untested squash/rebase or separate pushes.
- Keep main protected against force-pushes and deletion. Retry only positively identified macOS runner-acquisition failures, when both Linux jobs passed, the target remains current and the retry delay/limit allows it. Do not retry real failures, manual cancellations or unknown errors.
- Use separate PRs for independent work and clean obsolete branches safely after merge. Preserve attribution; do not invent licensing terms or commit private data.
