#!/usr/bin/python3
# tray.py NAME - guest: an ordinary program with an icon in the panel and a menu of three entries, like many; ends at SIGTERM
import gi, signal, sys
gi.require_version('Gtk', '3.0')
try:
    gi.require_version('AyatanaAppIndicator3', '0.1'); from gi.repository import AyatanaAppIndicator3 as A
except ValueError:
    gi.require_version('AppIndicator3', '0.1'); from gi.repository import AppIndicator3 as A
from gi.repository import Gtk, GLib
i = A.Indicator.new(sys.argv[1], 'dialog-information', A.IndicatorCategory.APPLICATION_STATUS); i.set_status(A.IndicatorStatus.ACTIVE)
m = Gtk.Menu()
for t in ('Open', 'Settings', 'Quit'): m.append(Gtk.MenuItem(label=t))
m.show_all(); i.set_menu(m); GLib.unix_signal_add(0, signal.SIGTERM, Gtk.main_quit); Gtk.main()
