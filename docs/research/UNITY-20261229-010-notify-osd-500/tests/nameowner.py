#!/usr/bin/python3
"""nameowner.py SECONDS [replace] - session of the user: another notification program's place: takes org.freedesktop.Notifications and keeps it"""
import sys
from gi.repository import Gio, GLib
flags = Gio.BusNameOwnerFlags.REPLACE if len(sys.argv) > 2 else Gio.BusNameOwnerFlags.NONE
l = GLib.MainLoop()
Gio.bus_own_name(Gio.BusType.SESSION, 'org.freedesktop.Notifications', flags, None,
                 lambda *a: print('has the name', flush=True), lambda *a: print('has not got the name', flush=True))
GLib.timeout_add_seconds(int(sys.argv[1]), l.quit)
l.run()
