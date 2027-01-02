#!/usr/bin/env bash
set -euo pipefail

if [ $# -ne 3 ]; then
  printf 'usage: ci/commit-headers.sh <base commit> <head commit> <pull request title>\n' >&2
  exit 2
fi

base="$1"
head="$2"
title="$3"

cd "$(dirname "$0")/.."

commits="$(git rev-list "$base..$head")"
if [ -z "$commits" ]; then
  printf 'error: no commits between %s and %s\n' "$base" "$head" >&2
  exit 1
fi

message="$(mktemp)"
trap 'rm -f "$message"' EXIT

printf '%s\n' "$title" >"$message"
ci/commit-header.sh "$message"

for commit in $commits; do
  git log -1 --format=%B "$commit" >"$message"
  ci/commit-header.sh "$message"
done
