#!/usr/bin/env bash
set -euo pipefail

msg_file="$1"
header="$(head -n 1 "$msg_file")"

types="feat|fix|test|refactor|build|docs|chore|revert"
pattern="^(${types})(\([a-z0-9-]+\))?: [a-z0-9].*[^.]$"

fail() {
  printf 'commit-msg: %s\n' "$1" >&2
  printf '  got: %s\n' "$header" >&2
  printf '  expected: type(scope): description  (types: %s)\n' "${types//|/, }" >&2
  exit 1
}

case "$header" in
  Merge* | fixup!* | squash!*) exit 0 ;;
esac

if [ "${#header}" -gt 72 ]; then
  fail "header is longer than 72 characters"
fi
if ! grep -Eq "$pattern" <<<"$header"; then
  fail "header does not match Conventional Commits"
fi
