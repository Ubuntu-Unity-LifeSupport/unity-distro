#!/bin/bash
# UNITY-20261210-001 (private) run 4: return-from-idle cycles. idle-delay 30 s (restored to 300 at the end).
# Each cycle: wait for IdleHint=yes (and the lock), unlock + chvt 7, one shift press via uinput, record the time from
# that input to the next IdleHint=yes. Xorg :0 traced with unarmed.bt for the whole run.
XPID=$1; N=${2:-10}; OUT=/tmp/u1001d; mkdir -p $OUT
export XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus
S=$(loginctl list-sessions --no-legend | awk '$4=="seat0" && $6=="user"{print $1}')
gsettings set org.gnome.desktop.session idle-delay "uint32 30"
sudo timeout -s INT $((N*90+60)) bpftrace --unsafe -B line /tmp/unarmed.bt $XPID > $OUT/trace.txt 2>&1 &
TS=$(date +%s.%N); echo "trace start $TS" > $OUT/cycles.txt
sudo python3 - $N $S >> $OUT/cycles.txt <<'PY'
import fcntl, os, struct, subprocess, sys, time
n, s = int(sys.argv[1]), sys.argv[2]
UI = lambda k: 0x40045500 | k
fd = os.open('/dev/uinput', os.O_WRONLY)
fcntl.ioctl(fd, UI(100), 1); fcntl.ioctl(fd, UI(101), 42)
os.write(fd, struct.pack('80sHHHHi64i64i64i64i', b'a-idle-1001', 3, 1, 1, 1, 0, *([0] * 256)))
fcntl.ioctl(fd, 0x5501)
def emit(t, c, v): os.write(fd, struct.pack('qqHHi', 0, 0, t, c, v)); os.write(fd, struct.pack('qqHHi', 0, 0, 0, 0, 0))
def prop(p): return subprocess.run(['loginctl', 'show-session', s, '-p', p, '--value'], capture_output=True, text=True).stdout.strip()
def wait_for(p, v, limit):
    t = time.time()
    while time.time() - t < limit:
        if prop(p) == v: return time.time()
        time.sleep(0.2)
    return None
wait_for('IdleHint', 'yes', 120); wait_for('LockedHint', 'yes', 30)
for i in range(n):
    subprocess.run(['loginctl', 'unlock-session', s]); subprocess.run(['chvt', '7']); time.sleep(3)
    emit(1, 42, 1); time.sleep(.08); emit(1, 42, 0); t_in = time.time()
    a = wait_for('IdleHint', 'no', 10)
    t_idle = wait_for('IdleHint', 'yes', 90)
    t_lock = wait_for('LockedHint', 'yes', 30)
    print('cycle %d input %.3f active_after %s idle_after %s lock_after %s' % (i, t_in,
          '%.2f' % (a - t_in) if a else '-', '%.2f' % (t_idle - t_in) if t_idle else '-', '%.2f' % (t_lock - t_in) if t_lock else '-'), flush=True)
fcntl.ioctl(fd, 0x5502)
PY
gsettings set org.gnome.desktop.session idle-delay "uint32 300"; echo "idle-delay back: $(gsettings get org.gnome.desktop.session idle-delay)" >> $OUT/cycles.txt
sudo pkill -INT -x bpftrace; wait
