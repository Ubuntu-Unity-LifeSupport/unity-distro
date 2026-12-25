#!/usr/bin/python3
# key.py DIGITS - root, test machine: type the digits and Enter on a uinput keyboard (login or unlock at LightDM's screen)
import fcntl, os, struct, sys, time
K = dict(zip('1234567890', range(2, 12)))
fd = os.open('/dev/uinput', os.O_WRONLY | os.O_NONBLOCK); fcntl.ioctl(fd, 0x40045564, 1)
for k in range(1, 120): fcntl.ioctl(fd, 0x40045565, k)
os.write(fd, struct.pack('80sHHHHi64i64i64i64i', b'test keyboard', 3, 1, 1, 1, 0, *[0] * 256)); fcntl.ioctl(fd, 0x5501); time.sleep(2)
def ev(k, v): os.write(fd, struct.pack('llHHi', 0, 0, 1, k, v) + struct.pack('llHHi', 0, 0, 0, 0, 0)); time.sleep(0.04)
for c in sys.argv[1]: ev(K[c], 1); ev(K[c], 0)
ev(28, 1); ev(28, 0); time.sleep(0.5)
