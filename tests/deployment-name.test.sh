#!/usr/bin/env bash
# Tests for .github/scripts/deployment-name.sh, which turns a branch name into
# the preview's S3 prefix and subdomain. Run: bash tests/deployment-name.test.sh
set -uo pipefail

script="$(cd "$(dirname "$0")/.." && pwd)/.github/scripts/deployment-name.sh"
failures=0

# Every name the script prints must be a valid DNS label.
dns_label='^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$'

expect() {
  local branch="$1" want="$2" got
  if ! got=$(bash "$script" "$branch" 2>/dev/null); then
    echo "FAIL: '$branch' exited non-zero, want '$want'"
    failures=$((failures + 1)); return
  fi
  if [ "$got" != "$want" ]; then
    echo "FAIL: '$branch' -> '$got', want '$want'"
    failures=$((failures + 1)); return
  fi
  if ! [[ "$got" =~ $dns_label ]]; then
    echo "FAIL: '$branch' -> '$got' is not a valid DNS label"
    failures=$((failures + 1)); return
  fi
  echo "ok:   '$branch' -> '$got'"
}

expect_error() {
  local label="$1"; shift
  if bash "$script" "$@" >/dev/null 2>&1; then
    echo "FAIL: $label should exit non-zero"
    failures=$((failures + 1)); return
  fi
  echo "ok:   $label exits non-zero"
}

a62=$(printf 'a%.0s' $(seq 62))
a63=$(printf 'a%.0s' $(seq 63))
a70=$(printf 'a%.0s' $(seq 70))

# Common branch names
expect "main" "main"
expect "feature/Login_Page" "feature-login-page"
expect "fix/header-spacing" "fix-header-spacing"
expect "dependabot/npm_and_yarn/vite-5.4.2" "dependabot-npm-and-yarn-vite-5-4-2"

# Hyphens collapse and are trimmed from both ends
expect "--Feature//Name--" "feature-name"

# Shell metacharacters can't survive: the name is used in commands and URLs
# shellcheck disable=SC2016 # single quotes on purpose: the branch name contains a literal $(...)
expect 'x$(curl evil.example)' "x-curl-evil-example"
expect 'a;rm -rf /;b' "a-rm-rf-b"

# DNS labels are at most 63 characters, and the cut can't leave a trailing hyphen
expect "$a70" "$a63"
expect "${a62}-tail" "$a62"

# Known limitation (see the README): different branches can map to one name
expect "feature/a_b" "feature-a-b"
expect "feature/a-b" "feature-a-b"

# Nothing usable, or no argument at all
expect_error "a branch of only symbols ('///')" "///"
expect_error "a missing argument"

if [ "$failures" -gt 0 ]; then
  echo "$failures test(s) failed"
  exit 1
fi
echo "All tests passed"
