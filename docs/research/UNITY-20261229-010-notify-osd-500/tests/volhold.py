#!/usr/bin/python3
"""volhold.py - root, test machine: a person at the volume keys, from a uinput keyboard: up held 20 s, down held 20 s (the desktop repeats the key
itself), then up and down in quick turns, 8 a second for 10 s, then mute 10 times"""
import fcntl, os, struct, time
fd = os.open('/dev/uinput', os.O_WRONLY | os.O_NONBLOCK)
for b in (1, 20): fcntl.ioctl(fd, 0x40045564, b)          # keys and repeat
for k in (113, 114, 115): fcntl.ioctl(fd, 0x40045565, k)  # mute, down, up
os.write(fd, struct.pack('80sHHHHi64i64i64i64i', b'p9 test volume keys', 3, 1, 4, 1, 0, *[0] * 256)); fcntl.ioctl(fd, 0x5501); time.sleep(2)
def ev(k, v): os.write(fd, struct.pack('llHHi', 0, 0, 1, k, v)); os.write(fd, struct.pack('llHHi', 0, 0, 0, 0, 0))
def note(t): print(time.strftime('%T'), t, flush=True)
note('up held'); ev(115, 1); time.sleep(20); ev(115, 0); time.sleep(0.5)
note('down held'); ev(114, 1); time.sleep(20); ev(114, 0); time.sleep(3)
note('quick turns')
for i in range(40):
    for k in (115, 114): ev(k, 1); time.sleep(0.06); ev(k, 0); time.sleep(0.065)
note('mute')
for i in range(10): ev(113, 1); time.sleep(0.08); ev(113, 0); time.sleep(0.3)
time.sleep(12); note('end'); fcntl.ioctl(fd, 0x5502)
