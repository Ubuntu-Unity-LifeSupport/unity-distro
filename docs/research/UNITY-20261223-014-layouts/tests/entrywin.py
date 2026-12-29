#!/usr/bin/python3
# entrywin.py NAME X [N] - test session: N ordinary windows (default 1) with a text field each; every change of a field goes to ~/p4/pw-NAME-n.txt
import sys
import gi
gi.require_version('Gtk', '3.0')
from gi.repository import Gtk, GLib
name, x = sys.argv[1], int(sys.argv[2])
GLib.set_prgname('p6' + name.lower())
for n in range(1, (int(sys.argv[3]) if len(sys.argv) > 3 else 1) + 1):
    w = Gtk.Window(title='%s%d' % (name, n))
    w.set_default_size(300, 90)
    e = Gtk.Entry()
    f = '/home/mike/p4/pw-%s-%d.txt' % (name, n)
    open(f, 'w').close()
    e.connect('changed', lambda e, f: open(f, 'w').write(e.get_text()), f)
    w.add(e)
    w.move(x, 120 + 160 * n)
    w.show_all()
Gtk.main()
