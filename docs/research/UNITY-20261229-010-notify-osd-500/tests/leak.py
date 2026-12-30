#!/usr/bin/python3
"""leak.py N KIND - target, session of mike: N notifications, each waits until the one before is gone from the queue; prints the
memory of notify-osd every 100. KIND: plain | icon (name) | image (64x64 image-data, another one each time) | long | sync (value, replaces)"""
import os, subprocess, sys, time
from gi.repository import Gio, GLib
N, kind = int(sys.argv[1]), sys.argv[2]
b = Gio.bus_get_sync(Gio.BusType.SESSION)
P = ('org.freedesktop.Notifications', '/org/freedesktop/Notifications', 'org.freedesktop.Notifications')
pid = int(subprocess.check_output(['ps', '-C', 'notify-osd', '-o', 'pid=']))
def mem():
    d = dict(l.split(':', 1) for l in open('/proc/%d/smaps_rollup' % pid).read().splitlines()[1:])
    return ' '.join('%s %.1f MB' % (k, int(d[k].split()[0]) / 1024) for k in ('Rss', 'Private_Dirty'))
print(kind, 'pid', pid, 'start', mem(), flush=True)
last = 0
t0 = time.time()
for i in range(1, N + 1):
    icon, hints, body = '', {}, 'message %d' % i
    if kind == 'icon': icon = ('x-office-calendar', 'mail-unread', 'dialog-information', 'user-available')[i % 4]
    if kind == 'long': body = ('word%d ' % i) * 120
    if kind == 'image':
        px = bytes((i * 7 + k * 13) % 256 for k in range(64)) * (64 * 4)
        hints['image-data'] = GLib.Variant('(iiibiiay)', (64, 64, 256, True, 8, 4, px))
    if kind == 'sync':
        icon = 'notification-audio-volume-high'; hints = {'value': GLib.Variant('i', i % 100), 'x-canonical-private-synchronous': GLib.Variant('s', 'volume')}
    while True:
        try:
            last = b.call_sync(*P, 'Notify', GLib.Variant('(susssasa{sv}i)', ('leak', 0, icon, 'title %d' % i, body, [], hints, -1)), None, 0, 5000).unpack()[0]
            break
        except GLib.Error as e:
            if 'stack-limit' not in e.message: print(e.message); sys.exit(1)
            time.sleep(1)
    if i % 100 == 0: print(i, 'number', last, 'after %d s' % (time.time() - t0), mem(), flush=True)
time.sleep(45); print('at rest', mem())
