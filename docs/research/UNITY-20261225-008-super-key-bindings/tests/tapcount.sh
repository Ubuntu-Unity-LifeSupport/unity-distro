#!/bin/bash
# tapcount.sh TAG - builder: fetch tap.py's pictures and count per tap length how often the Dash opened (the Dash's
# area differs from the reference picture). Prints the cycle numbers of the taps that did not open it.
cd /home/claude/work/a/1225-008 || exit 1; T=$1; mkdir -p pics/$T; scp -q "target:p4/$T-*.png" pics/$T/
m() { compare -metric RMSE \( "$1" -crop 500x300+80+60 \) \( "$2" -crop 500x300+80+60 \) null: 2>&1 | sed 's/.*(\(.*\))/\1/'; }
for d in $(ls pics/$T | sed -n "s/^$T-\([0-9.]*\)-[0-9]*\.png$/\1/p" | sort -u); do n=0; k=0; miss=""
  for f in $(ls pics/$T/$T-$d-*.png | sort -t- -k4 -n); do k=$((k+1)); v=$(m pics/$T/$T-ref.png $f); if awk "BEGIN{exit !($v > 0.05)}"; then n=$((n+1)); else miss="$miss $(basename $f .png | sed 's/.*-//')"; fi; done
  echo "$T: tap $d s: Dash opened $n of $k; not opened at tap number:${miss:- none}"; done
