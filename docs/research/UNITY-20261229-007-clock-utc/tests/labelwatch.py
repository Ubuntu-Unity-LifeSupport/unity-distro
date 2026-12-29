#!/usr/bin/python3
"""labelwatch.py - as mike, at boot (test unit): notes what the clock's label says from its first appearance on, for 90 s"""
import os
import time
from gi.repository import Gio, GLib
out = open('/home/mike/p4/label-%s.txt' % open('/proc/sys/kernel/random/boot_id').read()[:8], 'w', buffering=1)
os.environ['DBUS_SESSION_BUS_ADDRESS'] = 'unix:path=/run/user/1000/bus'
end = time.time() + 600
bus = None
last = first = None
while time.time() < end:
    try:
        if bus is None:
            bus = Gio.DBusConnection.new_for_address_sync('unix:path=/run/user/1000/bus', 9, None, None)  # client, message bus
        r = bus.call_sync('com.canonical.indicator.datetime', '/com/canonical/indicator/datetime', 'org.gtk.Actions', 'Describe',
                          GLib.Variant('(s)', ('desktop-header',)), None, Gio.DBusCallFlags.NO_AUTO_START, 500).unpack()
        label = r[0][2][0].get('label') if r[0][2] else ''
    except GLib.Error:
        label = None
    if label != last:
        now = time.time()
        if label and first is None:
            first = now
            end = now + 90
        out.write('%.3f %+.2f %s (local %s)\n' % (now, now - first if first else 0, label, time.strftime('%H:%M')))
        last = label
    time.sleep(0.05)
