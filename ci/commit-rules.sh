#!/usr/bin/env bash
set -euo pipefail

usage() {
  printf 'usage: ci/commit-rules.sh <base commit> <head commit>\n' >&2
  printf '       ci/commit-rules.sh --staged <file with the commit message>\n' >&2
  printf '       ci/commit-rules.sh --files <header> <tests.txt before> <tests.txt after> <file with the changed paths>\n' >&2
  exit 2
}

broken=no

judge() {
  local commit="$1" header="$2" before="$3" after="$4" paths="$5"
  while true; do
    case "$header" in
      'fixup! '*) header="${header#fixup! }" ;;
      'squash! '*) header="${header#squash! }" ;;
      *) break ;;
    esac
  done
  if [ ! -f "$before" ]; then
    return 0
  fi
  if [ ! -f "$after" ]; then
    printf 'error: %s: tests.txt is gone\n' "$commit" >&2
    broken=yes
    return 0
  fi
  awk -v commit="$commit" -v type="${header%%[(:]*}" -v before="$before" -v after="$after" '
    function complain(text) {
      print "error: " commit ": " text > "/dev/stderr"
      broken = 1
    }
    function is_test(path) {
      return path ~ /(^|\/)tests\// || path ~ /(^|\/)tests\.rs$/ || path ~ /^app\/smoke\//
    }
    FILENAME == before {
      was[++count_before] = $1 " " $2
      line_before[count_before] = $0
      in_before[$1 " " $2] = 1
      if (NF == 3) {
        failed_before[$1 " " $2] = 1
      }
      next
    }
    FILENAME == after {
      is[++count_after] = $1 " " $2
      line_after[count_after] = $0
      in_after[$1 " " $2] = 1
      if (NF == 3) {
        fails_after[$1 " " $2] = 1
      }
      next
    }
    {
      paths[++changed] = $0
    }
    END {
      if (type == "test") {
        for (i = 1; i <= changed; i++) {
          if (!is_test(paths[i]) && paths[i] != "tests.txt" && paths[i] !~ /\.(rs|swift)$/) {
            complain("a `test` commit changes tests, tests.txt and declarations, and this one changes " paths[i])
          }
        }
        for (i = 1; i <= count_after; i++) {
          if (!(is[i] in in_before) && !(is[i] in fails_after)) {
            complain("tests.txt has to expect the new test \"" is[i] "\" to fail")
          }
        }
        for (i = 1; i <= count_before; i++) {
          if ((was[i] in failed_before) && (was[i] in in_after) && !(was[i] in fails_after)) {
            complain("only a `feat` or `fix` commit can say that \"" was[i] "\" is no longer expected to fail")
          }
        }
      } else {
        for (i = 1; i <= changed; i++) {
          if (is_test(paths[i])) {
            complain("only a `test` commit changes a test, and this one changes " paths[i])
          }
        }
        if (type == "feat" || type == "fix") {
          for (i = 1; i <= count_after; i++) {
            if (!(is[i] in in_before)) {
              complain("only a `test` commit adds a test to tests.txt or removes one, and this one does that with \"" is[i] "\"")
            } else if ((is[i] in fails_after) && !(is[i] in failed_before)) {
              complain("only a `test` commit can say that \"" is[i] "\" is expected to fail")
            }
          }
          for (i = 1; i <= count_before; i++) {
            if (!(was[i] in in_after)) {
              complain("only a `test` commit adds a test to tests.txt or removes one, and this one does that with \"" was[i] "\"")
            }
            if ((was[i] in failed_before) && !(was[i] in fails_after)) {
              passes_now = 1
            }
          }
          if (!passes_now) {
            complain("a `" type "` commit makes at least one test pass that tests.txt expected to fail")
          }
        } else {
          same = count_before == count_after
          for (i = 1; same && i <= count_after; i++) {
            same = line_before[i] == line_after[i]
          }
          if (!same) {
            complain("only a `test`, `feat` or `fix` commit changes tests.txt")
          }
        }
      }
      exit broken
    }
  ' "$before" "$after" "$paths" || broken=yes
}

judge_trees() {
  local commit="$1" header="$2" before="$3" after="$4"
  if [ -z "${work:-}" ]; then
    work="$(mktemp -d)"
    trap 'rm -rf "$work"' EXIT
  fi
  git show "$before:tests.txt" >"$work/before" 2>/dev/null || rm -f "$work/before"
  git show "$after:tests.txt" >"$work/after" 2>/dev/null || rm -f "$work/after"
  git diff --name-only --no-renames "$before" "$after" | sed 's/^"\(.*\)"$/\1/' >"$work/paths"
  judge "$commit" "$header" "$work/before" "$work/after" "$work/paths"
}

if [ $# -eq 5 ] && [ "$1" = --files ]; then
  judge "this commit" "$2" "$3" "$4" "$5"
elif [ $# -eq 2 ] && [ "$1" = --staged ]; then
  if git rev-parse --verify --quiet HEAD >/dev/null && ! git rev-parse --verify --quiet MERGE_HEAD >/dev/null; then
    judge_trees "this commit" "$(head -n 1 "$2")" HEAD "$(git write-tree)"
  fi
elif [ $# -eq 2 ]; then
  base="$(git rev-parse --verify --quiet "$1^{commit}")" || usage
  head="$(git rev-parse --verify --quiet "$2^{commit}")" || usage
  for commit in $(git rev-list --reverse --no-merges "$base..$head"); do
    judge_trees "$(git log -1 --format=%h "$commit")" "$(git log -1 --format=%s "$commit")" "$commit^" "$commit"
  done
else
  usage
fi

if [ "$broken" = yes ]; then
  exit 1
fi
