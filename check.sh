#!/usr/bin/env bash
set -euo pipefail

if [ $# -ne 0 ]; then
  printf 'usage: ./check.sh\n' >&2
  exit 2
fi

cd "$(dirname "$0")"

say() { printf '%s\n' "$*"; }

scripts=(check.sh hooks/commit-msg hooks/pre-commit ci/install-tools.sh ci/commit-headers.sh)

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

say "check: rust toolchain"
pinned="$(sed -n 's/^channel = "\(.*\)"$/\1/p' rust-toolchain.toml)"
installed="$(rustc --version | cut -d ' ' -f 2)"
if [ "$installed" != "$pinned" ]; then
  printf 'error: rustc is %s, but rust-toolchain.toml pins %s\n' "$installed" "$pinned" >&2
  exit 1
fi

say "check: cargo fmt"
cargo fmt --all --check

say "check: cargo clippy"
cargo clippy --workspace --all-targets --locked -- --deny warnings

say "check: cargo test"
cargo test --workspace --locked

say "check: gitleaks"
gitleaks dir --no-banner --redact --verbose --log-level warn .

say "all checks passed"
