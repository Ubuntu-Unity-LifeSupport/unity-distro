#!/usr/bin/python3
# p8.py - target (UNITY-20261229-008): an ordinary session client of our own; registers as every program with libcsm-like code does, then waits
import os, sys, time
from gi.repository import Gio, GLib
open(os.path.expanduser('~/p4/p8.log'), 'a').write('%.2f start pid %d\n' % (time.time(), os.getpid()))
b = Gio.bus_get_sync(Gio.BusType.SESSION)
r = b.call_sync('org.gnome.SessionManager', '/org/gnome/SessionManager', 'org.gnome.SessionManager', 'RegisterClient',
                GLib.Variant('(ss)', ('p8', os.environ.get('DESKTOP_AUTOSTART_ID', ''))), None, 0, 5000, None)
path = r.unpack()[0]
def sig(c, s, p, i, name, a):
    if name in ('QueryEndSession', 'EndSession'):
        b.call_sync('org.gnome.SessionManager', path, 'org.gnome.SessionManager.ClientPrivate', 'EndSessionResponse', GLib.Variant('(bs)', (True, '')), None, 0, 2000, None)
    if name in ('EndSession', 'Stop'): loop.quit()
b.signal_subscribe('org.gnome.SessionManager', 'org.gnome.SessionManager.ClientPrivate', None, path, None, 0, sig)
loop = GLib.MainLoop(); loop.run()
