#!/usr/bin/env bash
# Turns a branch name into the preview's deployment name, which is both the
# S3 prefix and the subdomain. Output is a valid DNS label: lowercase letters,
# digits and hyphens, no leading or trailing hyphen, at most 63 characters.
#
# Usage: deployment-name.sh <branch-name>
#   feature/Login_Page -> feature-login-page
set -euo pipefail

branch="${1:?usage: deployment-name.sh <branch-name>}"

name=$(printf '%s' "$branch" \
  | tr '[:upper:]' '[:lower:]' \
  | tr -c 'a-z0-9-' '-' \
  | sed -E 's/-+/-/g; s/^-//; s/-$//' \
  | cut -c1-63 \
  | sed -E 's/-$//')

if [ -z "$name" ]; then
  echo "Branch name '$branch' has no characters usable in a subdomain" >&2
  exit 1
fi

printf '%s\n' "$name"
