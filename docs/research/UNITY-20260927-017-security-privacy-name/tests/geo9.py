#!/usr/bin/python3
"""geo9.py - the window of System Settings and the cells of its overview: place on the screen; what ends below the screen's edge"""
import gi
gi.require_version('Atspi', '2.0'); gi.require_version('Gdk', '3.0')
from gi.repository import Atspi, Gdk
Atspi.init(); S = Atspi.CoordType.SCREEN
H = Gdk.Display.get_default().get_monitor(0).get_geometry()
R = []


def w(o, d=0):
    if o is None or d > 25:
        return
    r = o.get_role_name()
    if r in ('frame', 'icon', 'scroll bar', 'scroll pane', 'layered pane') and o.get_component_iface():
        e = o.get_extents(S); R.append((r, (o.get_name() or '').replace('\u00ad', ''), e.x, e.y, e.width, e.height, o.get_state_set().contains(Atspi.StateType.SHOWING)))
    for i in range(o.get_child_count()):
        w(o.get_child_at_index(i), d + 1)


D = Atspi.get_desktop(0)
for i in range(D.get_child_count()):
    a = D.get_child_at_index(i)
    if a and a.get_name() == 'unity-control-center':
        w(a)
print('screen %dx%d' % (H.width, H.height))
for r in R:
    if r[0] == 'frame' or (r[6] and r[0] in ('scroll bar', 'scroll pane')): print('%-11s x %d y %d, %dx%d, ends at y %d' % (r[0], *r[2:6], r[3] + r[5]))
c = [r for r in R if r[0] == 'icon' and r[1] and r[5] > 60]
rows = {}
for r in c: rows.setdefault(r[3], []).append(r[1])
for y in sorted(rows): h = max(r[5] for r in c if r[3] == y); print('row y %d to %d%s, %d columns: %s' % (y, y + h, ' BELOW THE SCREEN' if y + h > H.height else '', len(rows[y]), ', '.join(rows[y])))
