#!/usr/bin/python3
# wheel.py X Y STEPS [W H] - root, test machine: the pointer to X,Y, then STEPS notches of the wheel (negative: down), from an ordinary uinput pointer, removed after it
import fcntl, os, struct, sys, time
x, y, n = (int(a) for a in sys.argv[1:4]); W, H = (int(a) for a in (sys.argv[4:6] or (1280, 800)))
def dev(rel):
    fd = os.open('/dev/uinput', os.O_WRONLY | os.O_NONBLOCK)
    for t in ((1, 2) if rel else (1, 3)): fcntl.ioctl(fd, 0x40045564, t)
    for k in (272, 273, 274): fcntl.ioctl(fd, 0x40045565, k)
    for a in ((0, 1, 8) if rel else (0, 1)): fcntl.ioctl(fd, 0x40045566 if rel else 0x40045567, a)
    mx = [0] * 64
    if not rel: mx[0] = mx[1] = 32767
    os.write(fd, struct.pack('80sHHHHi64i64i64i64i', b'p9 wheel' if rel else b'p9 test pointer', 3, 1, 2 + rel, 1, 0, *mx, *[0] * 192)); fcntl.ioctl(fd, 0x5501); return fd
a, r = dev(0), dev(1); time.sleep(1.5)
def ev(fd, *l):
    for t, c, v in l + ((0, 0, 0),): os.write(fd, struct.pack('llHHi', 0, 0, t, c, v))
    time.sleep(0.12)
ev(a, (3, 0, (x - 5) * 32767 // (W - 1)), (3, 1, (y - 5) * 32767 // (H - 1))); ev(a, (3, 0, x * 32767 // (W - 1)), (3, 1, y * 32767 // (H - 1))); time.sleep(.3)
for i in range(abs(n)): ev(r, (2, 8, 1 if n > 0 else -1))
time.sleep(.5)
for fd in (a, r): fcntl.ioctl(fd, 0x5502); os.close(fd)
