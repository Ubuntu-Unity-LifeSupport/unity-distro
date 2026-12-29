#!/usr/bin/python3
"""ptr.py - root, test machine: a uinput mouse with absolute axes and a wheel. move X Y | wheel N (down positive) | drag X1 Y1 X2 Y2 | wait S, one after the other"""
import fcntl, os, struct, sys, time
W, H = 1280, 800
fd = os.open('/dev/uinput', os.O_WRONLY | os.O_NONBLOCK)
for t in (1, 2, 3): fcntl.ioctl(fd, 0x40045564, t)
for k in (272, 273, 274): fcntl.ioctl(fd, 0x40045565, k)
fcntl.ioctl(fd, 0x40045566, 8)
for a in (0, 1): fcntl.ioctl(fd, 0x40045567, a)
mx = [0] * 64; mx[0] = mx[1] = 32767
os.write(fd, struct.pack('80sHHHHi64i64i64i64i', b'p9 test pointer wheel', 3, 1, 5, 1, 0, *mx, *[0] * 192)); fcntl.ioctl(fd, 0x5501); time.sleep(1.5)
def ev(*l):
    for t, c, v in l + ((0, 0, 0),): os.write(fd, struct.pack('llHHi', 0, 0, t, c, v))
    time.sleep(0.05)
def at(x, y): ev((3, 0, x * 32767 // (W - 1)), (3, 1, y * 32767 // (H - 1)))
a = sys.argv[1:]
while a:
    c = a.pop(0)
    if c == 'move': x, y = int(a.pop(0)), int(a.pop(0)); at(x - 5, y - 5); at(x - 2, y); at(x, y)
    elif c == 'wheel':
        n = int(a.pop(0))
        for i in range(abs(n)): ev((2, 8, -1 if n > 0 else 1)); time.sleep(0.1)
    elif c == 'drag':
        x, y, X, Y = (int(a.pop(0)) for i in range(4)); at(x, y); time.sleep(0.3); ev((1, 272, 1))
        for i in range(1, 11): at(x + (X - x) * i // 10, y + (Y - y) * i // 10)
        ev((1, 272, 0))
    elif c == 'wait': time.sleep(float(a.pop(0)))
time.sleep(0.5); fcntl.ioctl(fd, 0x5502)
