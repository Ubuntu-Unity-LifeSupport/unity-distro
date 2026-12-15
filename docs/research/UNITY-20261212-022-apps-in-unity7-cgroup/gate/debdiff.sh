#!/bin/bash
# UNITY-20261212-022: debdiff.sh CARD_DIR - file-level comparison of the debs of build-gate (e4cdfc1b) and build-gate2 (340dcc8b, changelog only).
# Compare the debs of build-gate and build-gate2 file by file: every file's sha256 inside data.tar, and the control fields.
set -u
C=$1; T=$(mktemp -d)
for d in build-gate build-gate2; do
  for f in $C/$d/*.deb; do
    p=$(dpkg-deb -f "$f" Package); mkdir -p "$T/$d/$p"; dpkg-deb -x "$f" "$T/$d/$p"; dpkg-deb -f "$f" > "$T/$d/$p.control"
  done
done
for p in $(ls $T/build-gate | grep -v control); do
  a=$(cd $T/build-gate/$p && find . -type f -exec sha256sum {} + | sort -k2); b=$(cd $T/build-gate2/$p && find . -type f -exec sha256sum {} + | sort -k2)
  echo "== $p: $(diff <(echo "$a") <(echo "$b") | grep '^[<>]' | awk '{print $3}' | sort -u | tr '\n' ' ')"
  diff $T/build-gate/$p.control $T/build-gate2/$p.control | sed 's/^/   control: /'
done
rm -rf -- "${T:?}"
