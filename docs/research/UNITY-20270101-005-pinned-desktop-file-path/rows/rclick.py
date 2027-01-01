#!/usr/bin/python3
# rclick.py X Y - root, test machine (UNITY-20270101-005): one right click, from a uinput pointer (taken from drag.py)
import fcntl, os, struct, sys, time
x, y = int(sys.argv[1]), int(sys.argv[2]); W, H = 1280, 800
fd = os.open('/dev/uinput', os.O_WRONLY | os.O_NONBLOCK)
for t in (1, 3): fcntl.ioctl(fd, 0x40045564, t)
for k in (272, 273, 274): fcntl.ioctl(fd, 0x40045565, k)
for a in (0, 1): fcntl.ioctl(fd, 0x40045567, a)
mx = [0] * 64; mx[0] = mx[1] = 32767
os.write(fd, struct.pack('80sHHHHi64i64i64i64i', b'p9 test pointer', 3, 1, 2, 1, 0, *mx, *[0] * 192)); fcntl.ioctl(fd, 0x5501); time.sleep(1.5)
def ev(*l):
    for t, c, v in l + ((0, 0, 0),): os.write(fd, struct.pack('llHHi', 0, 0, t, c, v))
    time.sleep(0.08)
def at(px, py): ev((3, 0, px * 32767 // (W - 1)), (3, 1, py * 32767 // (H - 1)))
at(x - 6, y - 6); at(x, y); time.sleep(0.5); ev((1, 273, 1)); time.sleep(0.12); ev((1, 273, 0)); time.sleep(0.6)
fcntl.ioctl(fd, 0x5502); os.close(fd)
