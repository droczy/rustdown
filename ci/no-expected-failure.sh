#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

if grep ' fails$' tests.txt; then
  printf 'error: tests.txt expects these tests to fail, and main takes no state in which a test fails\n' >&2
  exit 1
fi
