#!/bin/sh
# build.sh SRC - build the four lockscreen-related unit test binaries of the Unity tree at SRC (inside the chroot).
# Harness only: googletest 1.17 needs C++17 while Unity asks for C++14, and GCC 15 makes
# incompatible-pointer-types an error in tests/gmockvolume.c.
set -e
cd "$1"
[ -e .harness-applied ] || { sed -i 's/-std=c++14/-std=c++17/' CMakeLists.txt; touch .harness-applied; }
mkdir -p obj && cd obj
cmake .. -DCMAKE_C_FLAGS=-Wno-error=incompatible-pointer-types -DENABLE_UNIT_TESTS=ON -DENABLE_X_SUPPORT=ON -DCOMPIZ_BUILD_WITH_RPATH=FALSE -DCOMPIZ_PACKAGING_ENABLED=TRUE -DCOMPIZ_PLUGIN_INSTALL_TYPE=package > "$1.cmake.log" 2>&1
make -j4 test-glib-dbus-server test-gnome-session-manager test-screensaver-dbus-manager test-lockscreen-controller > "$1.make.log" 2>&1
