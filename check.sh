#!/usr/bin/env bash
# Run every check of the rustdown repo. The pre-commit hook runs this script.
# Stops at the first failing check. Changes nothing.
#
# Usage: ./check.sh [-h|--help]
set -euo pipefail

REPO="$(cd "$(dirname "$0")" && pwd)"
cd "$REPO"

if [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
  sed -n '2,5p' "$0" | sed 's/^# \{0,1\}//'
  exit 0
fi

say() { printf '%s\n' "$*"; }

BASH_SCRIPTS="check.sh hooks/commit-msg hooks/pre-commit"

say "check: bash syntax"
for f in $BASH_SCRIPTS; do
  bash -n "$f"
done

say "check: shellcheck"
# shellcheck disable=SC2086 # deliberate word list
shellcheck $BASH_SCRIPTS

say "check: shfmt"
# shellcheck disable=SC2086
shfmt -d -i 2 -ci $BASH_SCRIPTS

say "check: line budgets"
# Claude Code loads both files into every session, and the repo owner reads
# every change to them, so each line has to earn its place. A file that does
# not exist yet passes.
budget() {
  local file="$1" max="$2" lines
  [ -f "$file" ] || return 0
  lines="$(($(wc -l <"$file")))"
  if [ "$lines" -gt "$max" ]; then
    printf 'error: %s has %s lines, the budget is %s; remove a line first\n' \
      "$file" "$lines" "$max" >&2
    exit 1
  fi
}
budget SPEC.md 60
budget CLAUDE.md 30

say "check: gitleaks"
# Silent unless it finds something. Then it names the file and the line and
# keeps the secret itself out of the output.
gitleaks dir --no-banner --redact --verbose --log-level warn .

say "all checks passed"
