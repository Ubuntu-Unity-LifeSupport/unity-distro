#!/bin/sh
# run.sh - UNITY-20261225-004, on builder: the unit test of the plugin's private helpers (tests/test_unityshell_private.cpp)
# in a chroot, since the package build does not build the tests. Pristine archive of the package commit, chroot, build
# of the one test target, run. Output under /srv/build/A-1225-004 and ~/work/a/1225-004/ut/.
set -e
U=/home/claude/work/a/unity-distro-1225-004/packages/unity; B=/srv/build/A-1225-004; H=/home/claude/work/a/1225-004/ut
C=$(git -C $U rev-parse HEAD); echo "commit $C; start $(date -u +%FT%TZ)"
mkdir -p $B/tmp $B/srcdir/src && git -C $U archive $C | tar -x -C $B/srcdir/src
sh $H/make-chroot.sh $B/srcdir/src $B/ut > $H/chroot.log 2>&1; echo "chroot made $(date -u +%FT%TZ), rc $?"
sudo -n cp $H/build.sh $H/runtest.sh $H/dummy.conf $B/ut/
sh $H/enter.sh $B/ut sh /build.sh; echo "build rc $? $(date -u +%FT%TZ)"
sh $H/enter.sh $B/ut sh /runtest.sh > $H/unit-test-run.txt 2>&1; echo "test rc $? $(date -u +%FT%TZ)"
tail -5 $H/unit-test-run.txt
