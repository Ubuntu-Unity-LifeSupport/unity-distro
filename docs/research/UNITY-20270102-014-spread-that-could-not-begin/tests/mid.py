#!/usr/bin/python3
# mid.py X Y - root, test machine: a plain middle click
import fcntl, os, struct, sys, time
x, y = (int(a) for a in sys.argv[1:3]); b = 2; W, H = 1280, 800; code = {2: 274, 3: 273}[b]
fd = os.open('/dev/uinput', os.O_WRONLY | os.O_NONBLOCK)
for t in (1, 3): fcntl.ioctl(fd, 0x40045564, t)
for k in (272, 273, 274): fcntl.ioctl(fd, 0x40045565, k)
for a in (0, 1): fcntl.ioctl(fd, 0x40045567, a)
mx = [0] * 64; mx[0] = mx[1] = 32767
os.write(fd, struct.pack('80sHHHHi64i64i64i64i', b'p9 test pointer', 3, 1, 2, 1, 0, *mx, *[0] * 192)); fcntl.ioctl(fd, 0x5501); time.sleep(1.5)
def ev(*l):
    for t, c, v in l + ((0, 0, 0),): os.write(fd, struct.pack('llHHi', 0, 0, t, c, v))
def at(px, py): ev((3, 0, (px * 32767 + (W - 2)) // (W - 1)), (3, 1, (py * 32767 + (H - 2)) // (H - 1)))
for d in (4, 0): at(x - d, y - d); time.sleep(0.05)
time.sleep(0.3); ev((1, 274, 1)); time.sleep(0.08); ev((1, 274, 0)); time.sleep(0.5); fcntl.ioctl(fd, 0x5502)
