#!/usr/bin/python3
"""full13.py - target, session of mike: a full-screen window for 16 s; 3 s after it opens an ordinary notification with a button, 8 s after it an urgent one.
Prints for each second which windows of notify-osd are mapped (from the window list of the X server) and the signals."""
import subprocess
import time
import gi
gi.require_version('Gtk', '3.0')
gi.require_version('Wnck', '3.0')
from gi.repository import Gio, GLib, Gtk, Wnck

b = Gio.bus_get_sync(Gio.BusType.SESSION)
P = ('org.freedesktop.Notifications', '/org/freedesktop/Notifications', 'org.freedesktop.Notifications')
t0 = time.time()


def send(title, urgency):
    n = b.call_sync(*P, 'Notify', GLib.Variant('(susssasa{sv}i)', ('Film test', 0, 'x-office-calendar', title, 'text', ['a', 'Yes'], {'urgency': GLib.Variant('y', urgency)}, -1)), None, 0, 5000).unpack()[0]
    print('%4.1f sent %s as %d' % (time.time() - t0, title, n), flush=True)


def look():
    s = Wnck.Screen.get_default()
    s.force_update()
    a = s.get_active_window()
    print('%4.1f windows of notify-osd: %s | active: %s' % (time.time() - t0, [w.get_name() for w in s.get_windows() if w.get_class_group_name() == 'Notify-osd'], a and a.get_name()), flush=True)
    return True


w = Gtk.Window(title='film')
w.add(Gtk.Label(label='FILM'))
w.fullscreen()
w.show_all()
GLib.timeout_add_seconds(3, lambda: send('ordinary', 1))
GLib.timeout_add_seconds(8, lambda: send('urgent', 2))
GLib.timeout_add(2000, look)
GLib.timeout_add_seconds(16, lambda: w.destroy() or print('%4.1f film closed' % (time.time() - t0), flush=True))
GLib.timeout_add_seconds(23, Gtk.main_quit)
Gtk.main()
