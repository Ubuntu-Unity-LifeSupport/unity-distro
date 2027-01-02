#!/bin/bash
# mut198.sh - builder, test root: test-call-when-ready with the check of the clock before the call taken out, and put back; three runs each
E=/srv/build/A-1226-004/ut/enter2.sh
bash $E bash -c 'cd /w/u005; F=src/unity-shared/CallWhenReady.cpp; cp $F /w/u005/cwr.orig; sed -i "s/if (NowMs() >= deadline_)/if (false)/" $F; diff /w/u005/cwr.orig $F; cd b; nice -n 10 make -j3 test-call-when-ready > mut198.log 2>&1; echo "make $?"; cd tests; for i in 1 2 3; do timeout 120 ./test-call-when-ready 2>&1 | grep -a "PASSED\|FAILED"; done; cp /w/u005/cwr.orig /w/u005/$F; cd ..; nice -n 10 make -j3 test-call-when-ready > mut198b.log 2>&1; echo "back: make $?"; cd tests; timeout 120 ./test-call-when-ready 2>&1 | grep -a "PASSED\|FAILED"'
