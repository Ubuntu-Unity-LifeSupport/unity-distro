#!/bin/sh
# build.sh [MUTATION] - UNITY-20261220-002, inside the chroot. Harness-only change once (C++17, as UNITY-20261220-004),
# then build test-unityshell-private and run it with its gtest counts; without MUTATION also the unityshell plugin
# (compile check of unityshell.cpp). With MUTATION, /mutations/MUTATION.diff is applied for this build and reverted.
set -e
cd /src
[ -e .harness-applied ] || { sed -i 's/-std=c++14/-std=c++17/' CMakeLists.txt; touch .harness-applied; }
[ -z "${1:-}" ] || patch -p1 < /mutations/$1.diff
mkdir -p obj && cd obj
[ -e Makefile ] || cmake .. -DCMAKE_C_FLAGS=-Wno-error=incompatible-pointer-types -DENABLE_UNIT_TESTS=ON -DENABLE_X_SUPPORT=ON -DCOMPIZ_BUILD_WITH_RPATH=FALSE -DCOMPIZ_PACKAGING_ENABLED=TRUE -DCOMPIZ_PLUGIN_INSTALL_TYPE=package > /cmake.log 2>&1
rc=0
make -j4 test-unityshell-private > /make-${1:-fix}.log 2>&1 || rc=$?
if [ $rc = 0 ]; then
  T=$(find . -name test-unityshell-private -type f -perm -u+x | head -1)
  "$T" > /test-${1:-fix}.log 2>&1 || rc=$?
  echo "test exit $rc" >> /test-${1:-fix}.log
fi
if [ -z "${1:-}" ] && [ $rc = 0 ]; then
  make -j4 unityshell > /make-plugin.log 2>&1 || rc=$?
  echo "plugin build exit $rc" >> /make-plugin.log
fi
[ -z "${1:-}" ] || { cd /src; patch -R -p1 < /mutations/$1.diff; }
exit $rc
