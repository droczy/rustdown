#!/usr/bin/env bash
set -euo pipefail

fast=no
if [ $# -eq 1 ] && [ "$1" = --fast ]; then
  fast=yes
elif [ $# -ne 0 ]; then
  printf 'usage: ./check.sh [--fast]\n' >&2
  exit 2
fi
if [ "$fast" = yes ] && [ -n "${GITHUB_ACTIONS:-}" ]; then
  printf 'error: --fast leaves checks out, and on GitHub every check runs\n' >&2
  exit 2
fi
left_out=""

cd "$(dirname "$0")"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

say() { printf '%s\n' "$*"; }

scripts=(
  check.sh hooks/commit-msg hooks/pre-commit
  ci/commit-header.sh ci/commit-headers.sh ci/commit-rules.sh ci/every-commit.sh ci/install-tools.sh
  ci/jobs-without-runner.sh ci/no-expected-failure.sh ci/test-results.sh ci/test-the-checks.sh
)

say "check: bash syntax"
for script in "${scripts[@]}"; do
  bash -n "$script"
done

say "check: shellcheck"
shellcheck "${scripts[@]}"

say "check: shfmt"
shfmt -d -i 2 -ci "${scripts[@]}"

say "check: line budgets"
enforce_line_budget() {
  local file="$1" max="$2" lines
  [ -f "$file" ] || return 0
  lines="$(($(wc -l <"$file")))"
  if [ "$lines" -gt "$max" ]; then
    printf 'error: %s has %s lines, the budget is %s; remove a line first\n' \
      "$file" "$lines" "$max" >&2
    exit 1
  fi
}
enforce_line_budget SPEC.md 60
enforce_line_budget CLAUDE.md 30

say "check: the scripts that judge tests and commits"
if [ "$fast" = yes ] && changed="$(git status --porcelain -- ci hooks 2>/dev/null)" && [ -z "$changed" ]; then
  left_out="the cases for the scripts in ci and hooks, which did not change"
else
  ci/test-the-checks.sh
fi

say "check: tests.txt"
if grep -n -v -E '^(cargo|xcodebuild) [^ ]+( fails)?$' tests.txt; then
  printf 'error: a line of tests.txt has to read "<cargo|xcodebuild> <name>" or "<cargo|xcodebuild> <name> fails"\n' >&2
  exit 1
fi
if ! LC_ALL=C sort -c tests.txt || [ -n "$(cut -d ' ' -f 1,2 tests.txt | uniq -d)" ]; then
  printf 'error: tests.txt has to be sorted, and it names a test once\n' >&2
  exit 1
fi

say "check: rust toolchain"
pinned="$(sed -n 's/^channel = "\(.*\)"$/\1/p' rust-toolchain.toml)"
installed="$(rustc --version | cut -d ' ' -f 2)"
if [ "$installed" != "$pinned" ]; then
  printf 'error: rustc is %s, but rust-toolchain.toml pins %s\n' "$installed" "$pinned" >&2
  exit 1
fi

say "check: cargo fmt"
cargo fmt --all --check

say "check: cargo deny"
if ! report="$(cargo deny --color never --locked check --deny warnings bans licenses sources 2>&1)" ||
  grep -q '^warning' <<<"$report"; then
  printf '%s\n' "$report" >&2
  printf 'error: cargo deny failed or gave a warning\n' >&2
  exit 1
fi
say "$report"

say "check: cargo deny rejects a crate that is not on the list"
if report="$(cargo deny --color never --locked --manifest-path ci/unlisted-crate/Cargo.toml --config deny.toml check bans 2>&1)" ||
  ! grep -q "^error\[not-allowed\]: crate 'unlisted-crate " <<<"$report"; then
  printf '%s\n' "$report" >&2
  printf 'error: cargo deny did not reject a crate that the list in deny.toml does not name\n' >&2
  exit 1
fi

say "check: swift packages"
if grep -n 'SwiftPackage' app/rustdown.xcodeproj/project.pbxproj; then
  printf 'error: the app depends on a Swift package, and no rule covers such a dependency yet\n' >&2
  exit 1
fi

say "check: cargo clippy"
if grep -q ' fails$' tests.txt; then
  lints=(--allow unused_variables)
else
  lints=(--deny clippy::todo --deny clippy::unimplemented)
fi
cargo clippy --workspace --all-targets --locked -- --deny warnings "${lints[@]}"

say "check: cargo test"
cargo test --workspace --locked --no-run
status=0
cargo test --workspace --locked --no-fail-fast >"$work/cargo" 2>"$work/cargo-messages" || status=$?
if ! ci/test-results.sh cargo "$work/cargo" "$status"; then
  cat "$work/cargo-messages" "$work/cargo" >&2
  printf 'error: the tests that cargo runs did not end as tests.txt expects\n' >&2
  exit 1
fi

if [ "$(uname -s)" = Darwin ]; then
  app=(-project app/rustdown.xcodeproj -scheme rustdown -destination 'platform=macOS,arch=arm64')
  log="$work/xcodebuild"

  say "check: xcode"
  xcodebuild -version

  say "check: swift format"
  swift format lint --strict --recursive app

  say "check: xcodebuild build-for-testing"
  if ! xcodebuild build-for-testing -quiet "${app[@]}" >"$log" 2>&1 || grep -q 'warning: ' "$log"; then
    cat "$log" >&2
    printf 'error: the build of the app failed or gave a warning\n' >&2
    exit 1
  fi

  say "check: architecture and oldest macos of the app"
  products="$(xcodebuild -showBuildSettings "${app[@]}" 2>/dev/null | sed -n 's/^ *BUILT_PRODUCTS_DIR = //p')"
  binary="$products/rustdown.app/Contents/MacOS/rustdown"
  archs="$(lipo -archs "$binary")"
  minos="$(vtool -show-build "$binary" | sed -n 's/^ *minos //p' | xargs)"
  if [ "$archs" != arm64 ] || [ "$minos" != 27.0 ]; then
    printf 'error: the app is built for %s and macOS %s, but it has to be arm64 and 27.0\n' \
      "$archs" "$minos" >&2
    exit 1
  fi

  if [ "$fast" = yes ]; then
    left_out="${left_out:+$left_out; }the smoke test"
  else
    say "check: smoke test"
    status=0
    xcodebuild test-without-building "${app[@]}" \
      -test-timeouts-enabled YES \
      -default-test-execution-time-allowance 60 \
      -maximum-test-execution-time-allowance 60 >"$log" 2>&1 || status=$?
    if ! ci/test-results.sh xcodebuild "$log" "$status"; then
      cat "$log" >&2
      printf 'error: the tests that xcodebuild runs did not end as tests.txt expects\n' >&2
      exit 1
    fi
  fi
fi

say "check: gitleaks"
gitleaks dir --no-banner --redact --verbose --log-level warn .

if grep -q ' fails$' tests.txt; then
  say "tests that are expected to fail: $(grep -c ' fails$' tests.txt)"
fi
if [ -n "$left_out" ]; then
  say "the fast checks passed; left out: $left_out"
else
  say "all checks passed"
fi
