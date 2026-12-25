#!/usr/bin/env bash
# Plants one small fault at a time in a copy of the tree and says whether the
# suite notices.  Usage: tools/mutants.sh FILE_OF_MUTANTS
# Each line of the file: PATH|OLD TEXT|NEW TEXT, the old text once in PATH.
set -euo pipefail
list=$(realpath "$1"); top=$(git rev-parse --show-toplevel)
work=$(mktemp -d "${TMPDIR:-/tmp}/mutants.XXXXXX"); trap 'rm -rf -- "${work:?}"' EXIT
cp -r "$top"/{src,tests,config,alire,adacache.gpr,alire.toml} "$work"/
[ -d "$top/bin" ] && cp -r "$top/bin" "$work"/
cd "$work"; survived=0
build() { alr -n exec -- gprbuild -q -p -j0 -P tests/test_adacache.gpr; }
build
while IFS='|' read -r file old new; do
  [ -n "$file" ] || continue
  cp "$file" keep
  python3 - "$file" "$old" "$new" <<'P'
import sys
path, old, new = sys.argv[1:]
text = open(path).read()
assert text.count(old) == 1, f"{path}: {text.count(old)} of: {old}"
open(path, "w").write(text.replace(old, new))
P
  if ! build >log 2>&1; then echo "does not compile: $file: $new"; head -3 log
  elif timeout 120 tests/bin/debug/test_runner >log 2>&1; then
    echo "SURVIVED: $file: $old -> $new"; survived=1
  else echo "caught: $file: $new"; fi
  cp keep "$file"; touch "$file"
done <"$list"
exit $survived
