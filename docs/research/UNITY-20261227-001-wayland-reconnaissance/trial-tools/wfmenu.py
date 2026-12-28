#!/usr/bin/python3
# wfmenu.py [seconds] - throw-away trial (UNITY-20261227-001): asks Wayfire over its IPC for the focused view and its menu
# address, then lists the first two levels of that menu over D-Bus. Nothing of this is a product.
import json, os, socket, struct, sys, time
import gi
from gi.repository import Gio, GLib
K = ['kde-appmenu-service-name', 'kde-appmenu-object-path', 'gtk-shell-app-menu-path', 'gtk-shell-menubar-path',
     'gtk-shell-unique-bus-name', 'gtk-shell-window-object-path', 'gtk-shell-application-object-path']
def ask(method, data=None):
    s = socket.socket(socket.AF_UNIX); s.connect(os.environ['WAYFIRE_SOCKET'])
    b = json.dumps({'method': method, 'data': data or {}}).encode()
    s.sendall(struct.pack('<I', len(b)) + b)
    n = struct.unpack('<I', s.recv(4, socket.MSG_WAITALL))[0]
    return json.loads(s.recv(n, socket.MSG_WAITALL))
bus = Gio.bus_get_sync(Gio.BusType.SESSION)
def call(name, path, iface, method, args):
    return bus.call_sync(name, path, iface, method, args, None, Gio.DBusCallFlags.NONE, 3000, None).unpack()
def gtk(name, path):
    menus = {}; todo = [0]; seen = set()
    while todo:
        new = [g for g in todo if g not in seen]; seen.update(new); todo = []
        if not new: break
        for g, m, items in call(name, path, 'org.gtk.Menus', 'Start', GLib.Variant('(au)', (new,)))[0]:
            menus[(g, m)] = items
            for it in items:
                for k in (':section', ':submenu'):
                    if k in it: todo.append(it[k][0])
    def show(key, depth):
        for it in menus.get(tuple(key), []):
            if ':section' in it: show(it[':section'], depth); continue
            print('   ' + '  ' * depth + str(it.get('label')) + (' (' + it['action'] + ')' if 'action' in it else ''))
            if ':submenu' in it and depth < 1: show(it[':submenu'], depth + 1)
    show((0, 0), 0)
def dbusmenu(name, path):
    _, root = call(name, path, 'com.canonical.dbusmenu', 'GetLayout', GLib.Variant('(iias)', (0, 2, ['label'])))
    def show(node, depth):
        for c in node[2]:
            if c[1].get('label'): print('   ' + '  ' * depth + c[1]['label'])
            show(c, depth + 1)
    show(root, 0)
time.sleep(float(sys.argv[1]) if len(sys.argv) > 1 else 0)
for v in ask('unity/menus'):
    p = {k: v[k] for k in K if k in v}
    print('view', v['id'], repr(v.get('title')), 'app-id', v.get('app-id')); print('  address', p)
    try:
        if 'kde-appmenu-service-name' in p: print('  menu (dbusmenu):'); dbusmenu(p['kde-appmenu-service-name'], p['kde-appmenu-object-path'])
        if 'gtk-shell-menubar-path' in p: print('  menu (GTK menubar):'); gtk(p['gtk-shell-unique-bus-name'], p['gtk-shell-menubar-path'])
        if 'gtk-shell-app-menu-path' in p: print('  app menu (GTK):'); gtk(p['gtk-shell-unique-bus-name'], p['gtk-shell-app-menu-path'])
    except Exception as e: print('  ERROR', e)
