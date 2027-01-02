#!/usr/bin/python3
# reader.py - guest: what any reader of the screen does when it starts: asks every program for its objects. Walks the tree of unity-panel-service and counts what is in it
import gi
gi.require_version('Atspi', '2.0')
from gi.repository import Atspi
Atspi.init(); n = 0; menus = 0; names = []
def w(o, d=0):
    global n, menus
    if o is None or d > 12: return
    n += 1
    try: r = o.get_role_name(); c = o.get_child_count()
    except Exception: return
    if r == 'menu': menus += 1
    if d == 3: names.append((o.get_name() or '-')[:14])
    for i in range(min(c, 200)): w(o.get_child_at_index(i), d + 1)
D = Atspi.get_desktop(0)
for i in range(D.get_child_count()):
    a = D.get_child_at_index(i)
    if a and a.get_name() == 'unity-panel-service': w(a)
print('objects reached %d, menus %d, entries: %s' % (n, menus, ' '.join(names)))
