#!/bin/sh
# smoke.sh - UNITY-20261214-004, inside the dev chroot: build the patched notify-osd tree in /src (autogen, configure,
# make) and the two test helpers, then run each case in a fresh session bus with Xvfb, the screen-locker stand-in
# ss-stub and the built notify-osd. Each case prints whether notify-osd owns org.freedesktop.Notifications, the
# client's Notify replies and NotificationClosed signals (nclient), and notify-osd's mapped bubble windows at the end.
set -u
cd /src
# only src/ and data/: tests/test-apport.c needs the package's -std=gnu17 under GCC 15 (unrelated, already there)
[ -f Makefile ] || { NOCONFIGURE=1 ./autogen.sh > /src/autogen.log 2>&1 && ./configure --prefix=/usr > /src/configure.log 2>&1; }
make -C src -j4 > /src/make-src.log 2>&1; echo "build src rc=$? (warnings in held/stack/display/dnd/dbus/main.c: $(grep -cE '(held|stack|display|dnd|dbus|main)\.c:[0-9]+:[0-9]+: warning' /src/make-src.log), new held.c: $(grep -c 'held\.c:[0-9]*:[0-9]*: warning' /src/make-src.log))"
cp /src/data/*.gschema.xml /usr/share/glib-2.0/schemas/ && glib-compile-schemas /usr/share/glib-2.0/schemas
export XDG_RUNTIME_DIR=/tmp/xdg; mkdir -p -m 700 /tmp/xdg
gcc -o /tmp/ss-stub /dev-tools/ss-stub.c $(pkg-config --cflags --libs gio-2.0) && \
gcc -o /tmp/nclient /dev-tools/nclient.c $(pkg-config --cflags --libs gio-2.0) || exit 1

runcase() {  # runcase NAME STUB_ACTIVE STEP...
  name=$1; act=$2; shift 2
  echo "== case $name (locker active at start: $act)"
  dbus-run-session -- sh -c '
    Xvfb :7 -screen 0 1280x800x24 >/dev/null 2>&1 & X=$!; export DISPLAY=:7; sleep 1
    /tmp/ss-stub '"$act"' & S=$!; sleep 0.5
    /src/src/notify-osd > /tmp/nosd.log 2>&1 & N=$!; sleep 1.5
    echo "  owner of org.freedesktop.Notifications: $(gdbus call --session -d org.freedesktop.DBus -o /org/freedesktop/DBus -m org.freedesktop.DBus.NameHasOwner org.freedesktop.Notifications)"
    /tmp/nclient "$@" | sed "s/^/  /"
    echo "  notify-osd alive: $(kill -0 $N 2>/dev/null && echo yes || echo NO)"
    echo "  mapped notify-osd windows: $(xwininfo -root -children 2>/dev/null | grep -c "notify-osd")"
    grep -E "CRITICAL|WARNING|held" /tmp/nosd.log | head -5 | sed "s/^/  log: /"
    kill $N $S $X 2>/dev/null; wait 2>/dev/null' sh "$@"
}

runcase startup-unlocked 0 n:Mail:one s:12
runcase lock-three-two-apps 0 lock n:Mail:m1 n:Chat:c1 n:Chat:c2 s:1 unlock s:2
runcase lock-single 0 lock n:Mail:only s:1 unlock s:12
runcase critical-while-locked 0 lock n:Sys:crit:critical s:2 unlock s:1
runcase sync-while-locked 0 lock n:Vol:vol:sync s:1 unlock s:1
runcase close-held 0 lock n:A:x s:0.5 c:1 s:0.5 unlock s:2
runcase startup-locked 1 n:Mail:early s:1 unlock s:12
runcase relock-summary-pending 0 lock n:A:a1 n:B:b1 s:0.5 unlock s:0.3 lock s:1 n:C:c1 s:0.5 unlock s:2
