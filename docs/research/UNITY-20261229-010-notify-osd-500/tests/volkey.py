#!/usr/bin/python3
"""volkey.py N - root, test machine: N presses of the volume-up key from a uinput keyboard"""
import fcntl, os, struct, sys, time
fd = os.open('/dev/uinput', os.O_WRONLY | os.O_NONBLOCK)
fcntl.ioctl(fd, 0x40045564, 1)
for k in (114, 115): fcntl.ioctl(fd, 0x40045565, k)
os.write(fd, struct.pack('80sHHHHi64i64i64i64i', b'p9 test volume keys', 3, 1, 3, 1, 0, *[0] * 256)); fcntl.ioctl(fd, 0x5501); time.sleep(2)
def ev(t, c, v): os.write(fd, struct.pack('llHHi', 0, 0, t, c, v))
for i in range(int(sys.argv[1])):
    for v in (1, 0): ev(1, 115, v); ev(0, 0, 0); time.sleep(0.1)
    time.sleep(0.2)
time.sleep(1); fcntl.ioctl(fd, 0x5502)
