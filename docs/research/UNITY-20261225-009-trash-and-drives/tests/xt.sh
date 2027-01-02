#!/bin/bash
# xt.sh - builder, test root: the tests of the storage icons and of CallWhenReady (plain build in the tree of UNITY-20270101-005, no package)
E=/srv/build/A-1226-004/ut/enter2.sh; R=/srv/build/A-1225-009/unity
cd $R && git diff --name-only 496013ca > /srv/build/A-1225-009/files.txt
tar -c -C $R -T /srv/build/A-1225-009/files.txt | bash $E tar -x -m --no-same-owner -C /w/u005/src
bash $E bash -c 'cd /w/u005/b && cmake . > conf.log 2>&1; echo "conf rc $?"; X="test-call-when-ready"; T="test-launcher-icon test-trash-launcher-icon test-volume-launcher-icon test-file-manager-launcher-icon test-application-launcher-icon test-launcher-controller"; nice -n 10 make -k -j3 $X $T > make9.log 2>&1; echo "make rc $?"; grep -a -A6 "error:\|No rule" make9.log | head -60; grep -a "warning:.*\(CallWhenReady\|NemoFile\|StorageL\)" make9.log | head
cd tests; for i in 1 2 3; do timeout -k 5 120 ./$X > ../n-$X.$i.log 2>&1; echo "$X run $i rc $?"; grep -a "FAILED\|PASSED\|Failure\|WARNING" -A3 ../n-$X.$i.log | head -30; done
export NUX_FALLBACK_TEXTURE=TRUE; for t in $T; do timeout -k 5 300 ../../src/tests/dummy-xorg-test-runner.sh dbus-run-session ./$t > ../n-$t.log 2>&1; echo "$t rc $?: $(grep -a "PASSED  \]\|FAILED  \] [0-9]* test" ../n-$t.log | tr "\n" " ")"; grep -a "^\[  FAILED  \] Test" ../n-$t.log | sed "s/ (.*//" | sort -u | head; done'
date -u +%T
