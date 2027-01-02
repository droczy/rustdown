#!/usr/bin/env bash
set -euo pipefail

main() {
  local base head commit
  if [ $# -ne 2 ]; then
    printf 'usage: ci/every-commit.sh <base commit> <head commit>\n' >&2
    exit 2
  fi
  cd "$(dirname "$0")/.."
  base="$(git rev-parse --verify --quiet "$1^{commit}")" || base=""
  head="$(git rev-parse --verify --quiet "$2^{commit}")" || head=""
  if [ -z "$base" ] || [ -z "$head" ]; then
    printf 'error: %s or %s is not a commit\n' "$1" "$2" >&2
    exit 2
  fi
  if ! git diff --quiet || ! git diff --cached --quiet; then
    printf 'error: the working tree holds changes, and this script checks out other commits\n' >&2
    exit 1
  fi
  start="$(git symbolic-ref --quiet --short HEAD || git rev-parse HEAD)"
  trap 'git checkout --quiet "$start"' EXIT
  for commit in $(git rev-list --reverse "$base..$head"); do
    if [ "$commit" != "$head" ]; then
      printf 'every check for %s\n' "$(git log -1 --format='%h %s' "$commit")"
      git checkout --quiet --detach "$commit"
      ./check.sh
    fi
  done
}

main "$@"
