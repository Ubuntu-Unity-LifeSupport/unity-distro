#!/usr/bin/python3
# two.py X1 Y1 GAPMS X2 Y2 - root, test machine: two short clicks with one pointer, the second GAPMS after the release of the first
import fcntl, os, struct, sys, time
x1, y1, gap, x2, y2 = (int(a) for a in sys.argv[1:6]); W, H = 1280, 800
fd = os.open('/dev/uinput', os.O_WRONLY | os.O_NONBLOCK)
for t in (1, 3): fcntl.ioctl(fd, 0x40045564, t)
for k in (272, 273, 274): fcntl.ioctl(fd, 0x40045565, k)
for a in (0, 1): fcntl.ioctl(fd, 0x40045567, a)
mx = [0] * 64; mx[0] = mx[1] = 32767
os.write(fd, struct.pack('80sHHHHi64i64i64i64i', b'p9 test pointer', 3, 1, 2, 1, 0, *mx, *[0] * 192)); fcntl.ioctl(fd, 0x5501); time.sleep(1.5)
def ev(*l):
    for t, c, v in l + ((0, 0, 0),): os.write(fd, struct.pack('llHHi', 0, 0, t, c, v))
def at(px, py): ev((3, 0, (px * 32767 + (W - 2)) // (W - 1)), (3, 1, (py * 32767 + (H - 2)) // (H - 1)))
for d in (4, 0): at(x1 - d, y1 - d); time.sleep(0.05)
time.sleep(0.3); ev((1, 272, 1)); time.sleep(0.05); ev((1, 272, 0)); at(x2, y2); time.sleep(gap / 1000); ev((1, 272, 1)); time.sleep(0.05); ev((1, 272, 0)); time.sleep(0.5); fcntl.ioctl(fd, 0x5502)
