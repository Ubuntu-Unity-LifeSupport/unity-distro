#!/bin/sh
# run.sh BUILD - verifier scenario, inside the dev chroot. BUILD = stock | patched. One fresh session bus, Xvfb
# and ss-stub per case; dbus-monitor records Notify / NotificationClosed / GetActive / ActiveChanged.
B=$1; BIN=/verifier/$B/src/notify-osd; OUT=/verifier/out-$B
mkdir -p $OUT; ln -sfn $OUT /tmp/out
export XDG_RUNTIME_DIR=/tmp/xdg; mkdir -p -m 700 /tmp/xdg
gcc -o /tmp/ss-stub /dev-tools/ss-stub.c $(pkg-config --cflags --libs gio-2.0) &&
gcc -o /tmp/nclient /dev-tools/nclient.c $(pkg-config --cflags --libs gio-2.0) &&
gcc -o /tmp/xshot /verifier/xshot.c -lX11 || exit 1
echo "binary $BIN sha256 $(sha256sum $BIN | cut -d' ' -f1)"
P=x:/verifier/probe.sh
case_() {  # case_ NAME STEP...
  name=$1; shift
  echo "== $B case $name  start $(date -u +%T)Z"
  dbus-run-session -- sh -c '
    n=$1; shift
    Xvfb :7 -screen 0 1280x800x24 >/dev/null 2>&1 & X=$!; export DISPLAY=:7; sleep 1
    dbus-monitor "interface=org.freedesktop.Notifications" "interface=org.gnome.ScreenSaver" > /tmp/out/$n-dbus.txt 2>&1 & M=$!
    /tmp/ss-stub 0 & S=$!; sleep 0.5
    '"$BIN"' > /tmp/out/$n-nosd.log 2>&1 & N=$!; sleep 1.5
    echo "  Notifications owner: $(gdbus call --session -d org.freedesktop.DBus -o /org/freedesktop/DBus -m org.freedesktop.DBus.GetNameOwner org.freedesktop.Notifications 2>&1)"
    stdbuf -oL /tmp/nclient "$@" 2>&1 | sed "s/^/  /"
    echo "  notify-osd alive at end: $(kill -0 $N 2>/dev/null && echo yes || echo NO)"
    kill $M $N $S $X 2>/dev/null; wait 2>/dev/null' sh "$name" "$@"
  echo "  closed signals in dbus-monitor: $(grep -c 'member=NotificationClosed' $OUT/$name-dbus.txt)"
}
# 1: one ordinary while locked, then unlock; watch 1 s and 4 s after unlock, then wait out any timeout
case_ c1-single-locked lock s:1 n:Mail:only s:1 "${P} "c1-locked unlock s:1 "${P} "c1-unlock+1s s:3 "${P} "c1-unlock+4s s:10
# 2: three from two apps while locked
case_ c2-three-locked lock s:1 n:Mail:m1 n:Chat:c1 n:Chat:c2 s:1 "${P} "c2-locked unlock s:1 "${P} "c2-unlock+1s s:3 "${P} "c2-unlock+4s s:10
# 3: critical while locked
case_ c3-critical-locked lock s:1 n:Sys:crit:critical s:1 "${P} "c3-locked+1s unlock s:1 "${P} "c3-unlock+1s s:2
# 4: unlocked ordinary (regression)
case_ c4-unlocked n:Mail:plain s:1 "${P} "c4-unlocked+1s s:12
