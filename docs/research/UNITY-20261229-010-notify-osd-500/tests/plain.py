#!/usr/bin/python3
"""plain.py N - target, session of mike: N plain notifications, 20 a second (over a full-screen window they are not shown); prints the numbers"""
import sys, time
from gi.repository import Gio, GLib
b = Gio.bus_get_sync(Gio.BusType.SESSION)
n = []
try:
    for i in range(int(sys.argv[1])):
        n.append(b.call_sync('org.freedesktop.Notifications', '/org/freedesktop/Notifications', 'org.freedesktop.Notifications', 'Notify',
                             GLib.Variant('(susssasa{sv}i)', ('plain', 0, '', 'plain %d' % i, '', [], {}, -1)), None, 0, 5000).unpack()[0])
        time.sleep(0.05)
except GLib.Error as e:
    print(e.message)
print('sent', len(n), 'numbers', n[:1], 'to', n[-1:])
