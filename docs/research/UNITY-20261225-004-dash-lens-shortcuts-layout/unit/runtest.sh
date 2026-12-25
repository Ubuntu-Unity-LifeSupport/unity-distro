#!/bin/sh
# runtest.sh [gtest args] - UNITY-20261225-004, inside the chroot: Xorg with the dummy driver (nux needs
# XFree86-VidModeExtension, which Xvfb lacks), then test-unityshell-private.
export HOME=/tmp LIBGL_ALWAYS_SOFTWARE=1 DISPLAY=:99
Xorg :99 -config /dummy.conf -noreset -nolisten tcp -logfile /tmp/Xorg.log >/dev/null 2>&1 &
X=$!
for i in $(seq 50); do xdpyinfo >/dev/null 2>&1 && break; sleep 0.2; done
echo "VidMode extensions: $(xdpyinfo -queryExtensions | grep -c VidMode)"
cd /src/obj/tests
timeout 1500 dbus-run-session -- ./test-unityshell-private "$@"
rc=$?; kill $X; exit $rc
