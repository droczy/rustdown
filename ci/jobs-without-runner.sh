#!/usr/bin/env bash
set -euo pipefail

if [ $# -ne 2 ]; then
  printf 'usage: ci/jobs-without-runner.sh <run id> <attempt>\n' >&2
  exit 2
fi

run="$1"
attempt="$2"
attempts_run_again=3

leave() {
  printf 'attempt %s of run %s is left as it is: %s\n' "$attempt" "$run" "$1"
  exit 0
}

conclusion="$(gh api "repos/{owner}/{repo}/actions/runs/$run/attempts/$attempt" --jq .conclusion)"
if [ "$conclusion" != failure ]; then
  leave "its conclusion is $conclusion, not failure"
fi

jobs="$(gh api --paginate "repos/{owner}/{repo}/actions/runs/$run/attempts/$attempt/jobs?per_page=100" --jq '
  .jobs[]
  | [
      if .conclusion == "success" or .conclusion == "skipped" then "passed"
      elif .conclusion == "cancelled" and .runner_id == 0 and (.steps | length) == 0 then "no runner"
      elif .name == "check" and .conclusion == "failure" then "reports"
      else "ran"
      end,
      .name
    ]
  | @tsv
')"
printf '%s\n' "$jobs"
states="$(cut -f 1 <<<"$jobs")"

if grep -qx 'ran' <<<"$states"; then
  leave "a job ran and did not pass"
fi
if ! grep -qx 'no runner' <<<"$states"; then
  leave "every job got a runner"
fi
if [ "$attempt" -le "$attempts_run_again" ]; then
  printf 'attempt %s of run %s is run again: every job that did not pass got no runner\n' "$attempt" "$run"
  gh run rerun "$run" --failed
else
  leave "only the first $attempts_run_again attempts of a run are run again"
fi
