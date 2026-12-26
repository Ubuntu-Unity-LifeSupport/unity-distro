#!/bin/bash
# read.sh TAG [REFTAG] - on builder, in the directory of the fetched pictures of lens2.py (UNITY-20261225-004): for each
# picture TAG-NN-*.png say whether the Dash opened (its area against TAG-00-ref.png), which lens (the lens bar and the
# search field's hint against the us pictures 01..05 of REFTAG, default TAG), and whether the desktop's type-ahead box
# appeared (the letter went to the desktop).
T=$1; RT=${2:-$1}; R="330x75+110+48"
m() { compare -metric RMSE \( "$1" -crop $3 \) \( "$2" -crop $3 \) null: 2>&1 | sed 's/.*(\(.*\))/\1/'; }
for f in $(ls $T-*.png | grep -v ref); do
  d=$(m $T-00-ref.png $f 500x300+80+60); b=$(m $T-00-ref.png $f 260x60+1020+740); best=""; bv=9
  for l in "01-us-key_a:applications" "02-us-key_f:files" "03-us-key_m:music" "04-us-key_c:photos" "05-us-key_v:video"; do
    v=$(m $RT-${l%%:*}.png $f $R); if awk "BEGIN{exit !($v < $bv)}"; then bv=$v; best=${l##*:}; fi; done
  open=$(awk "BEGIN{print ($d > 0.05) ? \"opens\" : \"no\"}"); box=$(awk "BEGIN{print ($b > 0.05) ? \"letter to the desktop\" : \"-\"}")
  lens=$(awk "BEGIN{print ($d > 0.05 && $bv < 0.02) ? \"$best\" : (($d > 0.05) ? \"another view (nearest $best, $bv)\" : \"-\")}")
  printf "%-30s Dash %-5s lens %-14s %s\n" "${f%.png}" "$open" "$lens" "$box"; done
