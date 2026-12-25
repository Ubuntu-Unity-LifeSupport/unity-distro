#!/usr/bin/python3
# kdump.py - test machine, as mike (UNITY-20261225-003), read-only: what the keyboard indicator exports: the panel
# icon of its "indicator" action and the icon of each row of its menu (themed names, a file, or drawn bytes).
import gi
gi.require_version('Gio', '2.0')
from gi.repository import Gio, GLib
bus = Gio.bus_get_sync(Gio.BusType.SESSION)
def show(v):
    if v is None: return 'none'
    try: ic = Gio.Icon.deserialize(v)
    except Exception as e: return 'unreadable %r' % e
    if isinstance(ic, Gio.ThemedIcon): return 'themed ' + ','.join(ic.get_names()[:2])
    if isinstance(ic, Gio.FileIcon): return 'file ' + ic.get_file().get_path()
    if isinstance(ic, Gio.BytesIcon): return 'drawn by the indicator, %d bytes of image data' % ic.get_bytes().get_size()
    return type(ic).__name__
r = bus.call_sync('com.canonical.indicator.keyboard', '/com/canonical/indicator/keyboard', 'org.gtk.Actions', 'Describe',
                  GLib.Variant('(s)', ('indicator',)), None, 0, 3000, None)
state = r.unpack()[0][2][0]; print('panel: title %r icon: %s' % (state.get('title'), show(r.get_child_value(0).get_child_value(2).get_child_value(0).get_variant().lookup_value('icon', None))))
m = Gio.DBusMenuModel.get(bus, 'com.canonical.indicator.keyboard', '/com/canonical/indicator/keyboard/desktop')
def walk(model, depth, out):
    for i in range(model.get_n_items()):
        lab = model.get_item_attribute_value(i, 'label', None); ic = model.get_item_attribute_value(i, 'icon', None)
        if lab is not None or ic is not None: out.append('  menu row %-34r icon: %s' % (lab.unpack() if lab is not None else '', show(ic)))
        for link in ('section', 'submenu'):
            sub = model.get_item_link(i, link)
            if sub: walk(sub, depth + 1, out)
for n in range(4):
    out = []; walk(m, 0, out)
    loop = GLib.MainLoop(); GLib.timeout_add(400, loop.quit); loop.run()
print('\n'.join(out[:8]))
