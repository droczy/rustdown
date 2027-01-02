#!/usr/bin/env bash
set -euo pipefail

if [ $# -ne 3 ] || { [ "$1" != cargo ] && [ "$1" != xcodebuild ]; }; then
  printf 'usage: ci/test-results.sh <cargo|xcodebuild> <file with the output of the runner> <exit status of the runner>\n' >&2
  exit 2
fi
if [ ! -f tests.txt ]; then
  printf 'error: there is no tests.txt\n' >&2
  exit 1
fi

awk -v runner="$1" -v status="$3" -v opening="Test Case '-[" -v closing="]' " '
  function complain(text) {
    print "error: " text > "/dev/stderr"
    broken = 1
  }
  function judge(name, result) {
    if (name ~ / /) {
      complain("tests.txt cannot hold the name \"" name "\"")
    } else if (name in ran) {
      complain("two tests are called " name)
    } else {
      ran[name] = result
      lines[++shown] = "  " name " " result
      if (result == "ignored") {
        complain(name " was ignored, and no test is skipped")
      } else {
        if (result == "failed") {
          failed++
        } else {
          passed++
        }
        if (!(name in expected)) {
          complain(name " ran, but tests.txt does not name it")
        } else if (result == "failed" && expected[name] == "passes") {
          complain(name " failed")
        } else if (result == "passed" && expected[name] == "fails") {
          complain(name " passed, but tests.txt expects it to fail")
        }
      }
    }
  }
  FILENAME == "tests.txt" {
    if ($1 == runner) {
      expected[$2] = NF == 3 ? "fails" : "passes"
      named[++count] = $2
    }
    next
  }
  runner == "cargo" && match($0, / \.\.\. (ok|FAILED|ignored.*)$/) && index($0, "test ") == 1 {
    name = substr($0, 6, RSTART - 6)
    result = substr($0, RSTART + 5)
    sub(/ - should panic$/, "", name)
    if (result == "ok") {
      judge(name, "passed")
    } else if (result == "FAILED") {
      judge(name, "failed")
    } else {
      judge(name, "ignored")
    }
  }
  runner == "xcodebuild" && index($0, opening) == 1 && index($0, closing) > 0 {
    name = substr($0, length(opening) + 1, index($0, closing) - length(opening) - 1)
    split(substr($0, index($0, closing) + length(closing)), words, " ")
    sub(/ /, ".", name)
    if (words[1] == "passed" || words[1] == "failed") {
      judge(name, words[1])
    }
  }
  END {
    for (i = 1; i <= count; i++) {
      if (!(named[i] in ran)) {
        complain(named[i] " is in tests.txt, but it did not run")
      }
    }
    if (status == 0 && failed > 0) {
      complain(runner " ended with success, but a test failed")
    }
    if (status != 0 && failed == 0) {
      complain(runner " ended with status " status ", but no test failed")
    }
    if (broken) {
      exit 1
    }
    for (i = 1; i <= shown; i++) {
      print lines[i]
    }
    printf "%s: %d passed, %d failed as tests.txt expects\n", runner, passed, failed
  }
' tests.txt "$2"
