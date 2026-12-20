#!/usr/bin/env bash
set -euo pipefail

if [ $# -ne 1 ]; then
  printf 'usage: ci/install-tools.sh <directory>\n' >&2
  exit 2
fi

target="$1"
downloads="$(mktemp -d)"
trap 'rm -rf "$downloads"' EXIT
mkdir -p "$target"

download() {
  local repo="$1" tag="$2" asset="$3" sha256="$4"
  gh release download "$tag" --repo "$repo" --pattern "$asset" --dir "$downloads"
  if ! printf '%s  %s\n' "$sha256" "$downloads/$asset" | shasum -a 256 --check --status; then
    printf 'error: %s does not have the pinned checksum\n' "$asset" >&2
    exit 1
  fi
}

download koalaman/shellcheck v0.12.0 shellcheck-v0.12.0.linux.x86_64.tar.gz \
  11b3672390576d2dc9d7172d52d51a90f917100b07e0f840a1a96bcc6bc9294e
tar -xzf "$downloads/shellcheck-v0.12.0.linux.x86_64.tar.gz" -C "$downloads"
install -m 0755 "$downloads/shellcheck-v0.12.0/shellcheck" "$target/shellcheck"

download mvdan/sh v3.15.0 shfmt_v3.15.0_linux_amd64 \
  f2492d84c0608cccadabf7b1f94f0b669352f17c5d19ecac5f1418b6835f5e41
install -m 0755 "$downloads/shfmt_v3.15.0_linux_amd64" "$target/shfmt"

download gitleaks/gitleaks v8.30.1 gitleaks_8.30.1_linux_x64.tar.gz \
  551f6fc83ea457d62a0d98237cbad105af8d557003051f41f3e7ca7b3f2470eb
tar -xzf "$downloads/gitleaks_8.30.1_linux_x64.tar.gz" -C "$downloads" gitleaks
install -m 0755 "$downloads/gitleaks" "$target/gitleaks"
