#!/usr/bin/env bash
# Test the real scanner against a disposable Git index, never real credentials.
set -euo pipefail
scanner=${1:?Usage: update-privacy.sh /path/to/privacy-scan}
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
git init -q "$work/repo"
cd "$work/repo"
git config user.name "Privacy fixture"
git config user.email "fixture@example.invalid"
git config commit.gpgsign false
git config core.hooksPath /dev/null

printf '{}\n' > flake.lock
git add flake.lock
git commit -qm base
"$scanner" staged >"$work/scan.log" 2>&1
printf '{"nodes":{}}\n' > flake.lock
git add flake.lock
"$scanner" staged >"$work/scan.log" 2>&1

# Construct a wholly fabricated match at runtime; do not commit a full token.
token="ghp_$(printf '%s%s%s%s' 'Za9Fq2WmB' 'c4Kp7Rj8T' 'v3Hy6Nd1X' '0u5LrEeSs')"
printf '{"nodes":{"fixture":{"locked":{"private":"%s"}}}}\n' "$token" > flake.lock
git add flake.lock
# A clean working file cannot conceal a sensitive staged blob.
printf '{"nodes":{}}\n' > flake.lock
if "$scanner" staged >"$work/scan.log" 2>&1; then
  echo "Expected staged privacy scan to reject synthetic credential." >&2
  exit 1
fi
if grep -Fq -- "$token" "$work/scan.log"; then
  echo "Scanner did not redact the synthetic finding." >&2
  exit 1
fi
git add flake.lock
"$scanner" staged >"$work/scan.log" 2>&1

echo "Update privacy scanner regression passed."
