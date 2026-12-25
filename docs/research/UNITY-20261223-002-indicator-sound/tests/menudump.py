#!/usr/bin/python3
# menudump.py - test machine, as mike: print the sound indicator's exported menu (labels and actions), read-only
import gi, sys
gi.require_version('Gio', '2.0')
from gi.repository import Gio, GLib
bus = Gio.bus_get_sync(Gio.BusType.SESSION)
m = Gio.DBusMenuModel.get(bus, 'com.canonical.indicator.sound', '/com/canonical/indicator/sound/desktop')
seen = []
def walk(model, depth):
    seen.append(model); n = model.get_n_items()
    for i in range(n):
        lab = model.get_item_attribute_value(i, 'label', None); act = model.get_item_attribute_value(i, 'action', None)
        typ = model.get_item_attribute_value(i, 'x-canonical-type', None)
        if lab or act or typ: print('%s- %s  [%s]%s' % ('  ' * depth, lab.unpack() if lab else '', act.unpack() if act else '', ' ' + typ.unpack() if typ else ''))
        for link in ('section', 'submenu'):
            sub = model.get_item_link(i, link)
            if sub:
                if link == 'section': print('%s(section)' % ('  ' * depth))
                walk(sub, depth + 1)
ctx = GLib.MainContext.default()
def settle(ms):
    loop = GLib.MainLoop(); GLib.timeout_add(ms, loop.quit); loop.run()
for r in range(4): seen.clear(); import io, contextlib; buf = io.StringIO()
for r in range(4):
    buf = io.StringIO()
    with contextlib.redirect_stdout(buf): walk(m, 0)
    settle(400)
sys.stdout.write(buf.getvalue())
