#!/bin/bash
# UNITY-20261210-001 (private) run: one input, then quiet; trace the session Xorg, record the lock time
XPID=$1; DUR=${2:-400}; OUT=/tmp/u1001
mkdir -p $OUT
export XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus
S=$(loginctl list-sessions --no-legend | awk '$4=="seat0" && $6=="user"{print $1}')
echo "session $S idle-delay $(gsettings get org.gnome.desktop.session idle-delay) lock-delay $(gsettings get org.gnome.desktop.screensaver lock-delay 2>/dev/null)" > $OUT/info.txt
loginctl show-session $S -p Active -p LockedHint -p IdleHint | tr '\n' ' ' >> $OUT/info.txt; echo >> $OUT/info.txt
sudo timeout -s INT $DUR bpftrace --unsafe -B line /tmp/unarmed.bt $XPID > $OUT/trace.txt 2>&1 &
sleep 6
T0=$(date +%s.%N)
sudo python3 - <<'PY'
import fcntl, os, struct, time
UI = lambda n: 0x40045500 | n
fd = os.open('/dev/uinput', os.O_WRONLY)
fcntl.ioctl(fd, UI(100), 1); fcntl.ioctl(fd, UI(101), 42)
os.write(fd, struct.pack('80sHHHHi64i64i64i64i', b'a-idle-1001', 3, 1, 1, 1, 0, *([0] * 256)))
fcntl.ioctl(fd, 0x5501); time.sleep(3)
def emit(t, c, v): os.write(fd, struct.pack('qqHHi', 0, 0, t, c, v)); os.write(fd, struct.pack('qqHHi', 0, 0, 0, 0, 0))
emit(1, 42, 1); time.sleep(.08); emit(1, 42, 0)
print("input at", time.time())
time.sleep(1); fcntl.ioctl(fd, 0x5502)
PY
echo "T0 $T0" >> $OUT/info.txt
prev=""
while [ $(echo "$(date +%s.%N) - $T0 < $DUR - 8" | bc) = 1 ]; do
  st=$(loginctl show-session $S -p LockedHint -p IdleHint -p Active | tr '\n' ' ')
  [ "$st" != "$prev" ] && echo "$(echo "$(date +%s.%N) - $T0" | bc) $st" >> $OUT/states.txt && prev=$st
  sleep 1
done
wait
