#!/usr/bin/env bash
# Packages Skua's awk (this GoAWK fork) for Linux or macOS as
# skua-goawk-<version>-<target>.tar.gz, with <tarball>.sha256 next to it. Builds the binary for
# <target> first (GOOS/GOARCH from the triple, as the Skua CI builds it: -trimpath -s -w).
#
# Contents (under skua-goawk-<version>-<target>/):
#   awk               the binary
#   LICENSE.txt       GoAWK (MIT)
#   THIRD-PARTY.txt   the Go standard library's license (compiled in; no other modules)
#   SHA256SUMS        sha256 of every other file (sha256sum -c format)
#
# Usage: scripts/package-unix.sh --target <triple> --out <dir> [--version <v>]
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
target='' out='' version='dev'
while [[ $# -gt 0 ]]; do
    case "$1" in
        --target) target="$2"; shift 2 ;;
        --out) out="$2"; shift 2 ;;
        --version) version="$2"; shift 2 ;;
        *) echo "package-unix.sh: unknown argument: $1" >&2; exit 2 ;;
    esac
done
if [[ -z "$target" || -z "$out" ]]; then
    echo "usage: package-unix.sh --target <triple> --out <dir> [--version <v>]" >&2
    exit 2
fi
case "$target" in
    *-linux-*) goos=linux ;;
    *-apple-darwin) goos=darwin ;;
    *) echo "package-unix.sh: not a Linux or macOS target: $target" >&2; exit 2 ;;
esac
case "$target" in
    x86_64-*) goarch=amd64 ;;
    aarch64-*) goarch=arm64 ;;
    *) echo "package-unix.sh: unsupported architecture: $target" >&2; exit 2 ;;
esac

sha256() {
    if command -v sha256sum >/dev/null; then sha256sum "$@"; else shasum -a 256 "$@"; fi
}

name="skua-goawk-$version-$target"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
stage="$out/$name"
rm -rf "$stage" "$out/$name.tar.gz" "$out/$name.tar.gz.sha256"
mkdir -p "$stage"

(cd "$repo" && CGO_ENABLED=0 GOOS="$goos" GOARCH="$goarch" \
    go build -trimpath -ldflags "-s -w" -o "$stage/awk" .)
chmod 755 "$stage/awk"
cp "$repo/LICENSE.txt" "$stage/LICENSE.txt"
{
    echo "Skua's awk compiles in the Go standard library ($(go env GOVERSION)), under this license:"
    echo
    cat "$(go env GOROOT)/LICENSE"
} > "$stage/THIRD-PARTY.txt"

(cd "$stage" && sha256 LICENSE.txt THIRD-PARTY.txt awk > SHA256SUMS)
tar -C "$out" -czf "$out/$name.tar.gz" "$name"
(cd "$out" && sha256 "$name.tar.gz" > "$name.tar.gz.sha256")
echo "bundle   $stage"
echo "tarball  $out/$name.tar.gz ($(wc -c < "$out/$name.tar.gz" | tr -d ' ') bytes)"
echo "sha256   $(cut -d' ' -f1 "$out/$name.tar.gz.sha256")"
