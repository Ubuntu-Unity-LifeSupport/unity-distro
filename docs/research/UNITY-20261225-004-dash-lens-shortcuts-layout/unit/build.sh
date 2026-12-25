#!/bin/sh
# build.sh [MUTATION] - UNITY-20261225-004 (the harness of UNITY-20261224-004; one core), inside the chroot: harness-only changes once (C++17, the C warning flag, as
# UNITY-20261215-004), then build test-unityshell-private. With MUTATION, /mutations/MUTATION.diff is applied for this
# build and reverted afterwards.
set -e
cd /src
[ -e .harness-applied ] || { sed -i 's/-std=c++14/-std=c++17/' CMakeLists.txt; touch .harness-applied; }
[ -z "${1:-}" ] || patch -p1 < /mutations/$1.diff
mkdir -p obj && cd obj
[ -e Makefile ] || cmake .. -DCMAKE_C_FLAGS=-Wno-error=incompatible-pointer-types -DENABLE_UNIT_TESTS=ON -DENABLE_X_SUPPORT=ON -DCOMPIZ_BUILD_WITH_RPATH=FALSE -DCOMPIZ_PACKAGING_ENABLED=TRUE -DCOMPIZ_PLUGIN_INSTALL_TYPE=package > /cmake.log 2>&1
rc=0; make -j1 test-unityshell-private > /make-${1:-fix}.log 2>&1 || rc=$?
[ -z "${1:-}" ] || { cd /src; patch -R -p1 < /mutations/$1.diff; }
exit $rc
