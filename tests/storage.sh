#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export XDG_DATA_HOME="$tmp/data"
file="$XDG_DATA_HOME/quickshell/list.json"
storage() { bash scripts/persistent-list.sh "$1" list.json; }
test "$(storage read)" = '[]'
storage write <<< '["original"]'
if printf '["incomplete' | storage write; then exit 1; fi
test "$(storage read)" = '["original"]'
mv "$file" "$tmp/original"
ln -s "$tmp/original" "$file"
if storage read || storage write <<< '[]'; then exit 1; fi
test "$(cat "$tmp/original")" = '["original"]'
mv "$file" "$tmp/link"
mkdir "$file"
if storage read || storage write <<< '[]'; then exit 1; fi
test -z "$(ls -A "$file")"
echo "Storage tests passed"
