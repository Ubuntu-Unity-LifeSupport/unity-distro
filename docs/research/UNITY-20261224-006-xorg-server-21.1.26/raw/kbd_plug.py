#!/usr/bin/python3
# kbd_plug.py - as root on target: plug in a second keyboard (a uinput device), keep it 4 s, unplug it.
# An ordinary hotplug and removal of an input device, to see that the session's key bindings survive it
# (UNITY-20261224-006: the server now frees the passive grabs that name a removed device).
import fcntl, os, struct, time
fd = os.open('/dev/uinput', os.O_WRONLY | os.O_NONBLOCK); fcntl.ioctl(fd, 0x40045564, 1)
for k in range(1, 120): fcntl.ioctl(fd, 0x40045565, k)
os.write(fd, struct.pack('80sHHHHi64i64i64i64i', b'x6 second keyboard', 3, 1, 1, 1, 0, *[0] * 256)); fcntl.ioctl(fd, 0x5501)
time.sleep(4); fcntl.ioctl(fd, 0x5502); os.close(fd); time.sleep(2)
