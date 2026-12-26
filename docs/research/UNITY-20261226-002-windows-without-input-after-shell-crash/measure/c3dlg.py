#!/usr/bin/python3
# c3dlg.py - a window with a dialog transient for it (test client, ordinary GTK)
import gi; gi.require_version('Gtk', '3.0')
from gi.repository import Gtk, GLib
w = Gtk.Window(title='c3parent'); w.set_default_size(400, 300); w.show()
d = Gtk.Dialog(title='c3dialog', transient_for=w); d.set_default_size(200, 100); d.show()
import signal
GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGUSR1, lambda: (w.iconify(), True)[1])
GLib.timeout_add_seconds(90, Gtk.main_quit); Gtk.main()
