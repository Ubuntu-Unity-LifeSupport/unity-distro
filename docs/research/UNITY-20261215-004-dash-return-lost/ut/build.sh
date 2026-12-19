#!/bin/sh
# build.sh [MUTATION] - UNITY-20261215-004, inside the chroot: apply test.diff and fix.diff once (plus the harness-only
# C++17 and C warning changes of docs/upstream/unity-stale-pending-action), then build test-dashview. With MUTATION,
# /mutations/MUTATION.diff is applied on top for this build and reverted afterwards.
set -e
cd /src
[ -e .harness-applied ] || { patch -p1 < /test.diff; patch -p1 < /fix.diff; sed -i 's/-std=c++14/-std=c++17/' CMakeLists.txt; touch .harness-applied; }
[ -z "${1:-}" ] || patch -p1 < /mutations/$1.diff
mkdir -p obj && cd obj
[ -e Makefile ] || cmake .. -DCMAKE_C_FLAGS=-Wno-error=incompatible-pointer-types -DENABLE_UNIT_TESTS=ON -DENABLE_X_SUPPORT=ON -DCOMPIZ_BUILD_WITH_RPATH=FALSE -DCOMPIZ_PACKAGING_ENABLED=TRUE -DCOMPIZ_PLUGIN_INSTALL_TYPE=package > /cmake.log 2>&1
rc=0; make -j4 test-dashview > /make-${1:-fix}.log 2>&1 || rc=$?
[ -z "${1:-}" ] || { cd /src; patch -R -p1 < /mutations/$1.diff; }
exit $rc
