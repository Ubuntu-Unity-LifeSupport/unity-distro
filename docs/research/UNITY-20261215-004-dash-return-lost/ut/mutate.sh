#!/bin/sh
# mutate.sh - UNITY-20261215-004 on builder: for each mutation, build test-dashview with it (build.sh MUTATION applies
# and reverts it), run the tests into results/NN-MUTATION.txt, then rebuild the fix and rerun (results/09-fix-again.txt).
U=$(dirname "$0"); R=/srv/build/B-1215-004/ut; n=2
for m in m1-finish-no-activate m2-no-cancel-on-text-change m3-no-deadline m4-results-present-changed m5-no-300ms-rearm; do
  sh $U/enter.sh $R /build.sh $m > $U/results/0$n-$m-build.txt 2>&1; echo "build $m rc=$?" >> $U/results/summary.txt
  timeout 1200 sh $U/enter.sh $R /runtest.sh > $U/results/0$n-$m.txt 2>&1; echo "test $m rc=$? $(grep -E '^\[  (PASSED|FAILED)  \]' $U/results/0$n-$m.txt | tr '\n' ' ')" >> $U/results/summary.txt
  n=$((n+1))
done
sh $U/enter.sh $R /build.sh > $U/results/09-fix-again-build.txt 2>&1; echo "build fix rc=$?" >> $U/results/summary.txt
timeout 1200 sh $U/enter.sh $R /runtest.sh > $U/results/09-fix-again.txt 2>&1; echo "test fix rc=$? $(grep -E '^\[  (PASSED|FAILED)  \]' $U/results/09-fix-again.txt | tr '\n' ' ')" >> $U/results/summary.txt
echo DONE >> $U/results/summary.txt
