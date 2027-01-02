#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cases=0
wrong=0
status=0
mkdir "$work/results"

expect() {
  local shows="$1" outcome="$2" text="$3" wanted=0
  if [ "$outcome" = fails ]; then
    wanted=1
  fi
  cases=$((cases + 1))
  if [ "$status" -eq "$wanted" ]; then
    case "$(<"$work/said")" in
      *"$text"*) return 0 ;;
    esac
  fi
  wrong=$((wrong + 1))
  printf 'wrong: %s\n  it %s with "%s" in the output; the status was %s and the output:\n' \
    "$shows" "$outcome" "$text" "$status" >&2
  sed 's/^/    /' "$work/said" >&2
}

results() {
  local shows="$1" outcome="$2" text="$3" runner="$4" runner_status="$5" tests="$6" output="$7"
  if [ "$tests" = "no tests.txt" ]; then
    rm "$work/results/tests.txt"
  else
    printf '%b' "$tests" >"$work/results/tests.txt"
  fi
  printf '%b' "$output" >"$work/results/output"
  status=0
  (cd "$work/results" && "$root/ci/test-results.sh" "$runner" output "$runner_status") >"$work/said" 2>&1 || status=$?
  expect "$shows" "$outcome" "$text"
}

results "every test passes" passes "cargo: 2 passed, 0 failed as tests.txt expects" cargo 0 \
  'cargo one\ncargo two\n' \
  'test one ... ok\ntest two ... ok\n'
results "there is no test" passes "cargo: 0 passed, 0 failed as tests.txt expects" cargo 0 \
  '' \
  'running 0 tests\n\ntest result: ok. 0 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out\n'
results "a test fails that is expected to pass" fails "error: two failed" cargo 101 \
  'cargo one\ncargo two\n' \
  'test one ... ok\ntest two ... FAILED\n'
results "a test fails that is expected to fail" passes "cargo: 1 passed, 1 failed as tests.txt expects" cargo 101 \
  'cargo one\ncargo two fails\n' \
  'test one ... ok\ntest two ... FAILED\n'
results "a test passes that is expected to fail" fails "error: two passed, but tests.txt expects it to fail" cargo 0 \
  'cargo one\ncargo two fails\n' \
  'test one ... ok\ntest two ... ok\n'
results "a test runs that tests.txt does not name" fails "error: three ran, but tests.txt does not name it" cargo 0 \
  'cargo one\ncargo two\n' \
  'test one ... ok\ntest three ... ok\ntest two ... ok\n'
results "a test that tests.txt names does not run" fails "error: two is in tests.txt, but it did not run" cargo 0 \
  'cargo one\ncargo two\n' \
  'test one ... ok\n'
results "a test is ignored" fails "error: two was ignored, and no test is skipped" cargo 0 \
  'cargo one\ncargo two\n' \
  'test one ... ok\ntest two ... ignored\n'
results "a test is ignored with a reason" fails "error: two was ignored, and no test is skipped" cargo 0 \
  'cargo one\ncargo two\n' \
  'test one ... ok\ntest two ... ignored, too slow\n'
results "a test that expects a panic keeps its name" passes "cargo: 1 passed, 0 failed as tests.txt expects" cargo 0 \
  'cargo one\n' \
  'test one - should panic ... ok\n'
results "a test in a module is named with the module" passes "cargo: 1 passed, 0 failed as tests.txt expects" cargo 0 \
  'cargo buffer::tests::one\n' \
  'test buffer::tests::one ... ok\n'
results "a line that a test prints is no result" passes "cargo: 1 passed, 0 failed as tests.txt expects" cargo 0 \
  'cargo one\n' \
  'test one ... ok\nprinted by a test ... ok\n'
results "a doctest has a name that tests.txt cannot hold" fails 'error: tests.txt cannot hold the name "src/lib.rs - one (line 1)"' cargo 0 \
  'cargo one\n' \
  'test one ... ok\ntest src/lib.rs - one (line 1) ... ok\n'
results "two tests have one name" fails "error: two tests are called one" cargo 0 \
  'cargo one\n' \
  'test one ... ok\ntest one ... ok\n'
results "cargo fails although no test failed" fails "error: cargo ended with status 101, but no test failed" cargo 101 \
  'cargo one\n' \
  'test one ... ok\n'
results "cargo ends with success although a test failed" fails "error: cargo ended with success, but a test failed" cargo 0 \
  'cargo one fails\n' \
  'test one ... FAILED\n'
results "there is no tests.txt" fails "error: there is no tests.txt" cargo 0 \
  'no tests.txt' \
  'test one ... ok\n'
results "a test binary ends before it reports" fails "error: two is in tests.txt, but it did not run" cargo 101 \
  'cargo one\ncargo two\n' \
  'running 2 tests\n'
results "cargo does not run what xcodebuild runs" passes "cargo: 1 passed, 0 failed as tests.txt expects" cargo 0 \
  'cargo one\nxcodebuild smoke.SmokeTests.testOne\n' \
  'test one ... ok\n'
results "every test of the app passes" passes "xcodebuild: 2 passed, 0 failed as tests.txt expects" xcodebuild 0 \
  'xcodebuild smoke.SmokeTests.testOne\nxcodebuild smoke.SmokeTests.testTwo\n' \
  "Test Case '-[smoke.SmokeTests testOne]' started.\nTest Case '-[smoke.SmokeTests testOne]' passed (7.762 seconds).\nTest Case '-[smoke.SmokeTests testTwo]' passed (1.506 seconds).\n"
results "a test of the app fails that is expected to pass" fails "error: smoke.SmokeTests.testTwo failed" xcodebuild 65 \
  'xcodebuild smoke.SmokeTests.testOne\nxcodebuild smoke.SmokeTests.testTwo\n' \
  "Test Case '-[smoke.SmokeTests testOne]' passed (7.762 seconds).\nTest Case '-[smoke.SmokeTests testTwo]' failed (0.024 seconds).\n"
results "a test of the app fails that is expected to fail" passes "xcodebuild: 1 passed, 1 failed as tests.txt expects" xcodebuild 65 \
  'xcodebuild smoke.SmokeTests.testOne\nxcodebuild smoke.SmokeTests.testTwo fails\n' \
  "Test Case '-[smoke.SmokeTests testOne]' passed (7.762 seconds).\nTest Case '-[smoke.SmokeTests testTwo]' failed (0.024 seconds).\n"
results "xcodebuild runs no test" fails "error: smoke.SmokeTests.testOne is in tests.txt, but it did not run" xcodebuild 0 \
  'xcodebuild smoke.SmokeTests.testOne\n' \
  'Executed 0 tests, with 0 failures (0 unexpected) in 0.000 (0.000) seconds\n'

if [ "$wrong" -ne 0 ]; then
  printf 'error: %s of %s cases did not end as expected\n' "$wrong" "$cases" >&2
  exit 1
fi
printf 'the scripts judge %s cases as expected\n' "$cases"
