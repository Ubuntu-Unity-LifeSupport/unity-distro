#!/bin/sh
# runtest.sh SRC BINARY [gtest args] - run one unit test binary under Xorg+dummy and a private session bus.
# Xorg + dummy driver: nux needs XFree86-VidModeExtension, which Xvfb lacks.
export HOME=/tmp LIBGL_ALWAYS_SOFTWARE=1 DISPLAY=:99
S=$1 T=$2; shift 2
Xorg :99 -config /dummy.conf -noreset -nolisten tcp -logfile /tmp/Xorg.log >/dev/null 2>&1 &
X=$!
for i in $(seq 50); do xdpyinfo >/dev/null 2>&1 && break; sleep 0.2; done
cd "$S/obj/tests"
timeout 900 dbus-run-session -- ./$T "$@"
rc=$?; kill $X; exit $rc
