#!/bin/sh
# Regenerates src/snowball3 from a released Snowball compiler: its Rust runtime and the
# algorithms listed below, which this crate adds beside the Snowball 2.2.0 output in
# src/snowball. Usage: scripts/generate-snowball3.sh <snowball checkout at tag v3.2.1>
set -eu

SNOWBALL_TAG=v3.2.1
ALGORITHMS="ukrainian"

src=$1
root=$(cd "$(dirname "$0")/.." && pwd)
out=$root/src/snowball3

tag=$(git -C "$src" describe --tags --exact-match)
if [ "$tag" != "$SNOWBALL_TAG" ]; then
  echo "expected Snowball $SNOWBALL_TAG, found $tag" >&2
  exit 1
fi
make -C "$src" snowball >/dev/null

# Generated code and the runtime name their module `snowball`, an absolute path in this
# 2015-edition crate, so each `snowball::` becomes `snowball3::`.
rewrite() {
  sed 's/snowball::/snowball3::/g' "$1" >"$2"
}

mkdir -p "$out/algorithms"
rewrite "$src/rust/src/snowball/among.rs" "$out/among.rs"
rewrite "$src/rust/src/snowball/snowball_env.rs" "$out/snowball_env.rs"
rewrite "$src/rust/src/snowball/mod.rs" "$out/mod.rs"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
: >"$out/algorithms/mod.rs"
for algorithm in $ALGORITHMS; do
  cp "$src/algorithms/$algorithm.sbl" "$root/algorithms/$algorithm.sbl"
  "$src/snowball" "$src/algorithms/$algorithm.sbl" -rust -o "$tmp/${algorithm}_stemmer"
  rewrite "$tmp/${algorithm}_stemmer.rs" "$out/algorithms/${algorithm}_stemmer.rs"
  echo "pub mod ${algorithm}_stemmer;" >>"$out/algorithms/mod.rs"
done

rustfmt --edition 2015 "$out/mod.rs"
