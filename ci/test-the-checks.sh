#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cases=0
wrong=0
status=0
mkdir "$work/results"

while IFS= read -r name; do
  unset "$name"
done < <(git rev-parse --local-env-vars)
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
export GIT_AUTHOR_NAME=nobody GIT_AUTHOR_EMAIL=nobody@example.invalid
export GIT_COMMITTER_NAME=nobody GIT_COMMITTER_EMAIL=nobody@example.invalid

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

rule() {
  local shows="$1" outcome="$2" text="$3" header="$4" before="$5" after="$6" paths="$7"
  rm -f "$work/before" "$work/after"
  if [ "$before" != "no tests.txt" ]; then
    printf '%b' "$before" >"$work/before"
  fi
  if [ "$after" != "no tests.txt" ]; then
    printf '%b' "$after" >"$work/after"
  fi
  printf '%b' "$paths" >"$work/paths"
  status=0
  "$root/ci/commit-rules.sh" --files "$header" "$work/before" "$work/after" "$work/paths" >"$work/said" 2>&1 || status=$?
  expect "$shows" "$outcome" "$text"
}

rule "a test commit adds a test that is expected to fail" passes "" 'test(core): add a test' \
  'cargo old\n' 'cargo new fails\ncargo old\n' \
  'core/tests/new.rs\ntests.txt\n'
rule "a test commit adds a test that is expected to pass" fails 'tests.txt has to expect the new test "cargo new" to fail' 'test(core): add a test' \
  'cargo old\n' 'cargo new\ncargo old\n' \
  'core/tests/new.rs\ntests.txt\n'
rule "a test commit changes Rust and Swift sources, for declarations" passes "" 'test(core): add a test' \
  'cargo old\n' 'cargo new fails\ncargo old\n' \
  'app/rustdown/main.swift\ncore/src/lib.rs\ncore/tests/new.rs\ntests.txt\n'
rule "a test commit changes a script" fails "a \`test\` commit changes tests, tests.txt and declarations, and this one changes check.sh" 'test(core): add a test' \
  'cargo old\n' 'cargo new fails\ncargo old\n' \
  'check.sh\ncore/tests/new.rs\ntests.txt\n'
rule "a test commit changes a manifest" fails "and this one changes core/Cargo.toml" 'test(core): add a test' \
  'cargo old\n' 'cargo old\n' \
  'core/Cargo.toml\n'
rule "a test commit says that a test is no longer expected to fail" fails "only a \`feat\` or \`fix\` commit can say that \"cargo old\" is no longer expected to fail" 'test(core): say that a test passes' \
  'cargo old fails\n' 'cargo old\n' \
  'tests.txt\n'
rule "a test commit removes a test that was expected to fail" passes "" 'test(core): remove a test' \
  'cargo old fails\ncargo other\n' 'cargo other\n' \
  'core/tests/old.rs\ntests.txt\n'
rule "a test commit changes a test so that it is expected to fail" passes "" 'test(core): ask for more' \
  'cargo old\n' 'cargo old fails\n' \
  'core/tests/old.rs\ntests.txt\n'
rule "a feat commit makes a test pass" passes "" 'feat(core): do it' \
  'cargo old fails\n' 'cargo old\n' \
  'core/src/lib.rs\ntests.txt\n'
rule "a fix commit makes a test pass" passes "" 'fix: do it right' \
  'cargo old fails\n' 'cargo old\n' \
  'core/src/lib.rs\ntests.txt\n'
rule "a feat commit makes no test pass" fails "a \`feat\` commit makes at least one test pass that tests.txt expected to fail" 'feat(core): do it' \
  'cargo old fails\n' 'cargo old fails\n' \
  'core/src/lib.rs\n'
rule "a fix commit makes no test pass" fails "a \`fix\` commit makes at least one test pass that tests.txt expected to fail" 'fix(core): do it right' \
  'cargo old\n' 'cargo old\n' \
  'core/src/lib.rs\n'
rule "a feat commit changes a test" fails "only a \`test\` commit changes a test, and this one changes core/tests/old.rs" 'feat(core): do it' \
  'cargo old fails\n' 'cargo old\n' \
  'core/src/lib.rs\ncore/tests/old.rs\ntests.txt\n'
rule "a file called tests.rs is a test" fails "and this one changes core/src/buffer/tests.rs" 'feat(core): do it' \
  'cargo old fails\n' 'cargo old\n' \
  'core/src/buffer/tests.rs\ntests.txt\n'
rule "a file whose name only ends in tests.rs is no test" passes "" 'feat(core): do it' \
  'cargo old fails\n' 'cargo old\n' \
  'core/src/contests.rs\ntests.txt\n'
rule "the smoke tests are tests" fails "and this one changes app/smoke/SmokeTests.swift" 'feat(app): do it' \
  'xcodebuild old fails\n' 'xcodebuild old\n' \
  'app/smoke/SmokeTests.swift\ntests.txt\n'
rule "a feat commit adds a test to tests.txt" fails "only a \`test\` commit adds a test to tests.txt or removes one, and this one does that with \"cargo new\"" 'feat(core): do it' \
  'cargo old fails\n' 'cargo new\ncargo old\n' \
  'core/src/lib.rs\ntests.txt\n'
rule "a feat commit removes a test from tests.txt" fails "and this one does that with \"cargo other\"" 'feat(core): do it' \
  'cargo old fails\ncargo other\n' 'cargo old\n' \
  'core/src/lib.rs\ntests.txt\n'
rule "a feat commit says that a test is expected to fail" fails "only a \`test\` commit can say that \"cargo two\" is expected to fail" 'feat(core): do it' \
  'cargo one fails\ncargo two\n' 'cargo one\ncargo two fails\n' \
  'core/src/lib.rs\ntests.txt\n'
rule "a refactor commit changes code" passes "" 'refactor(core): move a thing' \
  'cargo old\n' 'cargo old\n' \
  'core/src/lib.rs\n'
rule "a refactor commit changes tests.txt" fails "only a \`test\`, \`feat\` or \`fix\` commit changes tests.txt" 'refactor(core): move a thing' \
  'cargo old fails\n' 'cargo old\n' \
  'core/src/lib.rs\ntests.txt\n'
rule "a build commit adds a line to tests.txt" fails "only a \`test\`, \`feat\` or \`fix\` commit changes tests.txt" 'build: add a thing' \
  'cargo old\n' 'cargo old\ncargo other\n' \
  'tests.txt\n'
rule "a chore commit removes a line from tests.txt" fails "only a \`test\`, \`feat\` or \`fix\` commit changes tests.txt" 'chore: tidy up' \
  'cargo old\ncargo other\n' 'cargo old\n' \
  'tests.txt\n'
rule "a docs commit changes a test" fails "only a \`test\` commit changes a test, and this one changes core/tests/old.rs" 'docs(core): say a thing' \
  'cargo old\n' 'cargo old\n' \
  'core/tests/old.rs\n'
rule "a commit before there was a tests.txt is not judged" passes "" 'build(check): add tests.txt' \
  'no tests.txt' 'cargo old\n' \
  'core/tests/old.rs\ntests.txt\n'
rule "a commit removes tests.txt" fails "this commit: tests.txt is gone" 'chore: drop a file' \
  'cargo old\n' 'no tests.txt' \
  'tests.txt\n'
rule "a fixup commit is judged like the commit that it fixes" passes "" 'fixup! test(core): add a test' \
  'cargo old\n' 'cargo new fails\ncargo old\n' \
  'core/tests/new.rs\ntests.txt\n'
rule "a squash commit is judged like the commit that it joins" passes "" 'squash! test(core): add a test' \
  'cargo old\n' 'cargo new fails\ncargo old\n' \
  'core/tests/new.rs\ntests.txt\n'
rule "a fixup commit for a feat commit changes a test" fails "only a \`test\` commit changes a test" 'squash! fixup! feat(core): do it' \
  'cargo old fails\n' 'cargo old\n' \
  'core/tests/old.rs\ntests.txt\n'
rule "a commit that only calls itself a merge is judged" fails "only a \`test\` commit changes a test, and this one changes core/tests/new.rs" "Merge branch 'main' into work" \
  'cargo old\n' 'cargo new\ncargo old\n' \
  'core/tests/new.rs\ntests.txt\n'

write() {
  mkdir -p "$(dirname "$work/repo/$1")"
  printf '%b' "$2" >"$work/repo/$1"
}
commit() {
  git -C "$work/repo" add -A
  git -C "$work/repo" commit -q -m "$1"
}
repo_with() {
  rm -rf "$work/repo"
  git -c init.defaultBranch=main init -q "$work/repo"
  write tests.txt "$1"
  commit 'chore: start'
  git -C "$work/repo" tag base
}
range() {
  status=0
  (cd "$work/repo" && "$root/ci/commit-rules.sh" base HEAD) >"$work/said" 2>&1 || status=$?
  expect "$1" "$2" "$3"
}
staged() {
  local shows="$1" outcome="$2" text="$3" header="$4"
  git -C "$work/repo" add -A
  printf '%s\n' "$header" >"$work/message"
  status=0
  (cd "$work/repo" && "$root/ci/commit-rules.sh" --staged "$work/message") >"$work/said" 2>&1 || status=$?
  expect "$shows" "$outcome" "$text"
}

repo_with 'cargo old\n'
write core/tests/new.rs 'a test\n'
write tests.txt 'cargo new fails\ncargo old\n'
commit 'test(core): add a test'
write core/src/lib.rs 'half of the code\n'
commit 'refactor(core): make room'
write core/src/lib.rs 'code\n'
write tests.txt 'cargo new\ncargo old\n'
commit 'feat(core): do it'
range "the commits of a pull request: a test, a refactoring, the code" passes ""
write core/tests/new.rs 'a test that asks for less\n'
commit 'feat(core): do more'
range "every commit of a pull request is judged, and the breach names its commit" fails "$(git -C "$work/repo" log -1 --format=%h): only a \`test\` commit changes a test, and this one changes core/tests/new.rs"

repo_with 'cargo old fails\n'
write core/src/lib.rs 'code\n'
commit 'feat(core): do it'
breach="$(git -C "$work/repo" log -1 --format=%h)"
write README.md 'words\n'
commit 'docs: say a thing'
range "a breach in a commit that is not the last" fails "$breach: a \`feat\` commit makes at least one test pass"

repo_with 'cargo old fails\n'
write $'app/smoke/\316\273.swift' 'a test that asks for less\n'
write $'core/src/\316\273/tests.rs' 'a test that asks for less\n'
write tests.txt 'cargo old\n'
commit 'feat: do it'
range "a file in app/smoke is a test, also when git quotes its path" fails 'and this one changes app/smoke/\316\273.swift'
range "a file called tests.rs is a test, also when git quotes its path" fails 'and this one changes core/src/\316\273/tests.rs'

repo_with 'cargo old\n'
git -C "$work/repo" checkout -q -b work
write core/src/lib.rs 'the same code in another form\n'
commit 'refactor(core): move a thing'
git -C "$work/repo" checkout -q main
write core/tests/new.rs 'a test\n'
commit 'chore: a commit that breaks a rule on main'
git -C "$work/repo" tag -f base >/dev/null
git -C "$work/repo" checkout -q work
git -C "$work/repo" merge -q --no-ff --no-commit main 2>/dev/null
staged "the hook does not judge a merge, whatever its header says" passes "" 'chore: bring main in'
commit 'chore: bring main in'
range "a merge that brings in what main holds is not judged" passes ""

repo_with 'cargo old fails\n'
write core/src/lib.rs 'code\n'
staged "the hook judges what is staged: a feat commit that makes no test pass" fails "this commit: a \`feat\` commit makes at least one test pass" 'feat(core): do it'
write tests.txt 'cargo old\n'
staged "the hook judges what is staged: a feat commit that makes a test pass" passes "" 'feat(core): do it'
staged "the hook judges what is staged: a docs commit that changes tests.txt" fails "only a \`test\`, \`feat\` or \`fix\` commit changes tests.txt" 'docs: say a thing'

every_commit() {
  local shows="$1" outcome="$2" text="$3"
  mkdir -p "$work/repo/ci"
  cp "$root/ci/every-commit.sh" "$work/repo/ci/every-commit.sh"
  : >"$work/checked"
  status=0
  CHECKED="$work/checked" "$work/repo/ci/every-commit.sh" base HEAD >"$work/said" 2>&1 || status=$?
  {
    printf 'checked:'
    tr '\n' ' ' <"$work/checked"
    printf '\nnow on %s\n' "$(git -C "$work/repo" symbolic-ref --short HEAD)"
  } >>"$work/said"
  expect "$shows" "$outcome" "$text"
}

repo_with 'cargo old\n'
write check.sh "#!/bin/sh\ncat name >>\"\$CHECKED\"\ntest ! -f broken\n"
chmod +x "$work/repo/check.sh"
write name 'first\n'
commit 'chore: first'
write name 'second\n'
commit 'chore: second'
write name 'third\n'
commit 'chore: third'
every_commit "every commit but the last is checked, in its order, and the checkout returns" passes "$(printf 'checked:first second \nnow on main')"
write name 'changed and not committed\n'
every_commit "no commit is checked out while the working tree holds changes" fails "$(printf 'error: the working tree holds changes, and this script checks out other commits\nchecked:\nnow on main')"
git -C "$work/repo" checkout -q name
write broken 'yes\n'
write name 'fourth\n'
commit 'chore: fourth, and broken'
rm "$work/repo/broken"
write name 'fifth\n'
commit 'chore: fifth'
write name 'sixth\n'
commit 'chore: sixth'
every_commit "the first commit whose checks fail ends the run" fails "$(printf 'checked:first second third fourth \nnow on main')"

if [ "$wrong" -ne 0 ]; then
  printf 'error: %s of %s cases did not end as expected\n' "$wrong" "$cases" >&2
  exit 1
fi
printf 'the scripts judge %s cases as expected\n' "$cases"
