#!/usr/bin/python3
"""notif.py SECONDS TITLE:BODY:ACTIONS[:TIMEOUT[:URGENCY[:REPLACES]]] ... - target, in the session of mike

An ordinary client: sends the messages one after the other from one
connection, prints the number each one gets, and then every signal that
comes back. ACTIONS: key=label,key=label or empty. REPLACES: the index (from
1) of the message whose number is given as replaces_id. A message "CLOSE:n"
takes message n back."""
import sys
import time
from gi.repository import Gio, GLib

bus = Gio.bus_get_sync(Gio.BusType.SESSION)
D = ('org.freedesktop.Notifications', '/org/freedesktop/Notifications', 'org.freedesktop.Notifications')
t0 = time.time()
ids = []


def signal(_c, _s, _p, _i, name, args):
    print('  +%.1f s %s %s' % (time.time() - t0, name, args.unpack()), flush=True)


bus.signal_subscribe(None, D[2], None, D[1], None, 0, signal)
for m in sys.argv[2:]:
    f = m.split(':')
    if f[0] == 'CLOSE':
        bus.call_sync(*D, 'CloseNotification', GLib.Variant('(u)', (ids[int(f[1]) - 1],)), None, 0, -1)
        print('  CloseNotification(%d) sent' % ids[int(f[1]) - 1], flush=True)
        continue
    f += [''] * (6 - len(f))
    acts = [x for a in f[2].split(',') if a for x in a.split('=')]
    hints = {'urgency': GLib.Variant('y', int(f[4] or 1))}
    rep = ids[int(f[5]) - 1] if f[5] else 0
    r = bus.call_sync(*D, 'Notify', GLib.Variant('(susssasa{sv}i)', ('Проверка', rep, 'x-office-calendar', f[0], f[1], acts, hints, int(f[3] or -1))),
                      None, 0, -1).unpack()[0]
    ids.append(r)
    print('  "%s" replaces %d -> number %d' % (f[0], rep, r), flush=True)
    time.sleep(1)
loop = GLib.MainLoop()
GLib.timeout_add_seconds(int(sys.argv[1]), loop.quit)
loop.run()
