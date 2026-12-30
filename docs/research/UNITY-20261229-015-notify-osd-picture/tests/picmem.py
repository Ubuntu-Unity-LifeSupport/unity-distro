#!/usr/bin/python3
"""picmem.py N HINT - target, session of mike: one notification, updated twice a second N times, each time with another 128x128 picture (64 KB, right size) under HINT.
Prints the private memory of notify-osd before, every 100 and at rest."""
import subprocess
import sys
import time
from gi.repository import Gio, GLib

N, hint = int(sys.argv[1]), sys.argv[2]
b = Gio.bus_get_sync(Gio.BusType.SESSION)
P = ('org.freedesktop.Notifications', '/org/freedesktop/Notifications', 'org.freedesktop.Notifications')


def notify(old, i, hints):
    return b.call_sync(*P, 'Notify', GLib.Variant('(susssasa{sv}i)', ('picmem', old, '', 'Picture', 'number %d' % i, [], hints, -1)), None, 0, 5000).unpack()[0]


def mem():
    pid = int(subprocess.check_output(['ps', '-C', 'notify-osd', '-o', 'pid=']))
    d = dict(x.split(':', 1) for x in open('/proc/%d/smaps_rollup' % pid).read().splitlines()[1:])
    return 'pid %d private %.1f MB' % (pid, int(d['Private_Dirty'].split()[0]) / 1024)


last = 0
for i in range(1, 21):  # warm up without pictures
    last = notify(last, i, {})
    time.sleep(0.5)
print(subprocess.check_output(['dpkg-query', '-W', 'notify-osd'], text=True).strip(), hint, 'start', mem(), flush=True)
for i in range(1, N + 1):
    px = bytes((i * 7 + k * 13) % 256 for k in range(128)) * (128 * 4)
    last = notify(last, i, {hint: GLib.Variant('(iiibiiay)', (128, 128, 512, True, 8, 4, px))})
    time.sleep(0.5)
    if i % 100 == 0:
        print(i, 'id', last, mem(), flush=True)
time.sleep(15)
print('at rest', mem())
