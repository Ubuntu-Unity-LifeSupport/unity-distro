#!/usr/bin/python3
"""title14.py [find TEXT] - names of the windows of System Settings; find: TEXT into its search field as one insert"""
import sys
import gi
gi.require_version('Atspi', '2.0')
from gi.repository import Atspi
Atspi.init()
D = Atspi.get_desktop(0)


def entry(o, d=0):
    if o is None or d > 25:
        return None
    if o.get_role_name() == 'text' and o.get_state_set().contains(Atspi.StateType.SHOWING):
        return o
    for i in range(o.get_child_count()):
        r = entry(o.get_child_at_index(i), d + 1)
        if r:
            return r


for i in range(D.get_child_count()):
    a = D.get_child_at_index(i)
    if a and a.get_name() == 'unity-control-center':
        print([a.get_child_at_index(k).get_name() for k in range(a.get_child_count())])
        if sys.argv[1:2] == ['find']:
            e = entry(a)
            e.set_text_contents(sys.argv[2])
