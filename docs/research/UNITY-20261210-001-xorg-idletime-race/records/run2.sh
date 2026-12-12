#!/bin/bash
# UNITY-20261210-001 (private) run 2: N inputs (shift, 1 px mouse move alternating) every P s; trace the session Xorg
XPID=$1; N=${2:-30}; P=${3:-7}; OUT=/tmp/u1001b; DUR=$((N*P+20))
mkdir -p $OUT
sudo timeout -s INT $DUR bpftrace --unsafe -B line /tmp/unarmed.bt $XPID > $OUT/trace.txt 2>&1 &
sleep 6
sudo python3 - $N $P > $OUT/inputs.txt <<'PY'
import fcntl, os, struct, sys, time
n, p = int(sys.argv[1]), float(sys.argv[2])
UI = lambda k: 0x40045500 | k
fd = os.open('/dev/uinput', os.O_WRONLY)
for ev in (1, 2): fcntl.ioctl(fd, UI(100), ev)
for k in (42, 0x110): fcntl.ioctl(fd, UI(101), k)
for r in (0, 1): fcntl.ioctl(fd, UI(102), r)
os.write(fd, struct.pack('80sHHHHi64i64i64i64i', b'a-idle-1001', 3, 1, 1, 1, 0, *([0] * 256)))
fcntl.ioctl(fd, 0x5501); time.sleep(3)
def emit(t, c, v): os.write(fd, struct.pack('qqHHi', 0, 0, t, c, v)); os.write(fd, struct.pack('qqHHi', 0, 0, 0, 0, 0))
for i in range(n):
    if i % 2: emit(2, 0, 1 if i % 4 == 1 else -1); print('mouse', time.time(), flush=True)
    else: emit(1, 42, 1); time.sleep(.08); emit(1, 42, 0); print('shift', time.time(), flush=True)
    time.sleep(p)
fcntl.ioctl(fd, 0x5502)
PY
wait
