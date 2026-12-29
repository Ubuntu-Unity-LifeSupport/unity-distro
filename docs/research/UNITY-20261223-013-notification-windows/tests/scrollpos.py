#!/usr/bin/python3
"""scrollpos.py - session of mike: the value of the scroll bar in notify-osd's windows, from the accessibility tree"""
import gi
gi.require_version('Atspi', '2.0')
from gi.repository import Atspi
Atspi.init()
def walk(o):
    if o is None: return
    if o.get_role_name() == 'scroll bar' and o.get_value_iface(): print('scroll bar %.0f of %.0f' % (o.get_current_value(), o.get_maximum_value()))
    if o.get_state_set().contains(Atspi.StateType.FOCUSED): print('focus: %s "%s"' % (o.get_role_name(), o.get_name()))
    for i in range(o.get_child_count()): walk(o.get_child_at_index(i))
d = Atspi.get_desktop(0)
for i in range(d.get_child_count()):
    a = d.get_child_at_index(i)
    if a and 'notify-osd' in (a.get_name() or ''): walk(a)
