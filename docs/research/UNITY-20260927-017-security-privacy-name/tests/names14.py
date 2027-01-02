#!/usr/bin/python3
"""names14.py - reads the accessibility tree of System Settings: labels and icons, in order, that are showing"""
import gi
gi.require_version('Atspi', '2.0')
from gi.repository import Atspi
Atspi.init()
D = Atspi.get_desktop(0)


def walk(o, d=0):
    if o is None or d > 25:
        return
    try:
        r, n = o.get_role_name(), (o.get_name() or '')
        if n and o.get_state_set().contains(Atspi.StateType.SHOWING) and r in ('label', 'icon', 'table cell', 'text', 'layered pane'):
            print('%-12s %s' % (r, n.replace('\u00ad', '(soft hyphen)')))
        for i in range(o.get_child_count()):
            walk(o.get_child_at_index(i), d + 1)
    except Exception as e:
        print('error', e)


for i in range(D.get_child_count()):
    a = D.get_child_at_index(i)
    if a and a.get_name() == 'unity-control-center':
        walk(a)
