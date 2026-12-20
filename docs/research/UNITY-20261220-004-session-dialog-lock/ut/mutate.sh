#!/bin/sh
# mutate.sh - UNITY-20261220-004 on builder: the fix, then each mutation (build.sh applies and reverts it), then the fix
# again; results in results/, one line per step in results/summary.txt.
U=$(dirname "$0"); R=/srv/build/A-1220-004/ut; n=1
run() { tag=$1; m=$2
  sh $U/enter.sh $R /build.sh $m > $U/results/0$n-$tag-build.txt 2>&1; echo "build $tag rc=$?" >> $U/results/summary.txt
  timeout 1200 sh $U/enter.sh $R /runtest.sh > $U/results/0$n-$tag.txt 2>&1
  echo "test $tag rc=$? $(grep -E '^\[  (PASSED|FAILED)  \]' $U/results/0$n-$tag.txt | tr '\n' ' ')" >> $U/results/summary.txt
  n=$((n+1)); }
run fix ""
for m in m1-no-visible-check m2-no-forward-check m3-no-handler m4-no-input-blocked-check; do run $m $m; done
run fix-again ""
echo DONE >> $U/results/summary.txt
