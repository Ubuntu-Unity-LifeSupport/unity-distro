#!/usr/bin/python3
# items.py - guest: how many objects unity-panel-service gives to a reader that starts (org.a11y.atspi.Cache.GetItems, the first thing libatspi asks), by role; menus without a living parent entry stay in this list
import gi, collections
gi.require_version('Gio', '2.0')
from gi.repository import Gio, GLib
s = Gio.bus_get_sync(Gio.BusType.SESSION)
a = s.call_sync('org.a11y.Bus', '/org/a11y/bus', 'org.a11y.Bus', 'GetAddress', None, None, 0, 3000).unpack()[0]
F = Gio.DBusConnectionFlags
b = Gio.DBusConnection.new_for_address_sync(a, F.AUTHENTICATION_CLIENT | F.MESSAGE_BUS_CONNECTION, None, None)
c = lambda n, p, i, m, v=None: b.call_sync(n, p, i, m, v, None, 0, 5000).unpack()
import subprocess
pid = int(subprocess.run(['pidof', 'unity-panel-service'], capture_output=True, text=True).stdout.split()[0])
for n in c('org.freedesktop.DBus', '/', 'org.freedesktop.DBus', 'ListNames')[0]:
    if n[0] == ':' and c('org.freedesktop.DBus', '/', 'org.freedesktop.DBus', 'GetConnectionUnixProcessID', GLib.Variant('(s)', (n,)))[0] == pid:
        r = c(n, '/org/a11y/atspi/cache', 'org.a11y.atspi.Cache', 'GetItems')[0]
        k = collections.Counter(x[-3] if isinstance(x[-3], int) else x[7] for x in r)
        print('given to a new reader %d, menus %d' % (len(r), k.get(33, 0)))
