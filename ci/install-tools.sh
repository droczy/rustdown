#!/usr/bin/env bash
set -euo pipefail

if [ $# -ne 1 ]; then
  printf 'usage: ci/install-tools.sh <directory>\n' >&2
  exit 2
fi

target="$1"
downloads="$(mktemp -d)"
trap 'rm -rf "$downloads"' EXIT
mkdir -p "$target/bin"

case "$(uname -s) $(uname -m)" in
  "Linux x86_64")
    shellcheck_asset=shellcheck-v0.12.0.linux.x86_64.tar.gz
    shellcheck_sha256=11b3672390576d2dc9d7172d52d51a90f917100b07e0f840a1a96bcc6bc9294e
    shfmt_asset=shfmt_v3.15.0_linux_amd64
    shfmt_sha256=f2492d84c0608cccadabf7b1f94f0b669352f17c5d19ecac5f1418b6835f5e41
    gitleaks_asset=gitleaks_8.30.1_linux_x64.tar.gz
    gitleaks_sha256=551f6fc83ea457d62a0d98237cbad105af8d557003051f41f3e7ca7b3f2470eb
    cargo_deny_asset=cargo-deny-0.22.3-x86_64-unknown-linux-musl.tar.gz
    cargo_deny_sha256=f035cdae94653ba549241b4ef9e442b35649e9f7f5c1ee462381571763a9ff8c
    rust_host=x86_64-unknown-linux-gnu
    rust_sha256=1ca5a637c974ee38f38baf6d2bc697d87dc9c221579982d00b44a179f67a8858
    ;;
  "Darwin arm64")
    shellcheck_asset=shellcheck-v0.12.0.darwin.aarch64.tar.gz
    shellcheck_sha256=c014f7e5f766d68c9ce6f2cd322f8c2b7e531dc7ad7f008b30ec76b6d606a307
    shfmt_asset=shfmt_v3.15.0_darwin_arm64
    shfmt_sha256=f47c095e05b61181986ae2043ff5025b6b7232ac194a75f519ab3f8e364653a9
    gitleaks_asset=gitleaks_8.30.1_darwin_arm64.tar.gz
    gitleaks_sha256=b40ab0ae55c505963e365f271a8d3846efbc170aa17f2607f13df610a9aeb6a5
    cargo_deny_asset=cargo-deny-0.22.3-aarch64-apple-darwin.tar.gz
    cargo_deny_sha256=be9bf38764d7b87998a27cd1897e507161bd6ac18fca12609cb292b6853ba4c9
    rust_host=aarch64-apple-darwin
    rust_sha256=c0fdffa51b000e7f7a4bb80d3d230a83cf2da4d7161793093d379fe8c1ec2a9e
    ;;
  *)
    printf 'error: no pinned tools for %s %s\n' "$(uname -s)" "$(uname -m)" >&2
    exit 1
    ;;
esac

verify() {
  local file="$1" sha256="$2"
  if ! printf '%s  %s\n' "$sha256" "$downloads/$file" | shasum -a 256 --check --status; then
    printf 'error: %s does not have the pinned checksum\n' "$file" >&2
    exit 1
  fi
}

from_github() {
  local repo="$1" tag="$2" asset="$3" sha256="$4"
  gh release download "$tag" --repo "$repo" --pattern "$asset" --dir "$downloads"
  verify "$asset" "$sha256"
}

from_github koalaman/shellcheck v0.12.0 "$shellcheck_asset" "$shellcheck_sha256"
tar -xzf "$downloads/$shellcheck_asset" -C "$downloads"
install -m 0755 "$downloads/shellcheck-v0.12.0/shellcheck" "$target/bin/shellcheck"

from_github mvdan/sh v3.15.0 "$shfmt_asset" "$shfmt_sha256"
install -m 0755 "$downloads/$shfmt_asset" "$target/bin/shfmt"

from_github gitleaks/gitleaks v8.30.1 "$gitleaks_asset" "$gitleaks_sha256"
tar -xzf "$downloads/$gitleaks_asset" -C "$downloads" gitleaks
install -m 0755 "$downloads/gitleaks" "$target/bin/gitleaks"

from_github EmbarkStudios/cargo-deny 0.22.3 "$cargo_deny_asset" "$cargo_deny_sha256"
tar -xzf "$downloads/$cargo_deny_asset" -C "$downloads"
install -m 0755 "$downloads/${cargo_deny_asset%.tar.gz}/cargo-deny" "$target/bin/cargo-deny"

rust="rust-1.101.0-$rust_host"
curl --fail --silent --show-error --location \
  --output "$downloads/$rust.tar.xz" "https://static.rust-lang.org/dist/$rust.tar.xz"
verify "$rust.tar.xz" "$rust_sha256"
tar -xJf "$downloads/$rust.tar.xz" -C "$downloads"
"$downloads/$rust/install.sh" --prefix="$target" --disable-ldconfig \
  --components="rustc,cargo,rust-std-$rust_host,rustfmt-preview,clippy-preview"
