#!/bin/bash
# first-label.sh - restart the clock with timedated at rest, read the label every 20 ms: what is shown first, for how long
export LC_ALL=C XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus
python3 - <<"P"
import subprocess, time
from gi.repository import Gio, GLib
b = Gio.bus_get_sync(Gio.BusType.SESSION)
subprocess.run(["systemctl", "--user", "restart", "--no-block", "indicator-datetime.service"])
t0 = time.time(); last = None
while time.time() - t0 < 6:
    try:
        r = b.call_sync("com.canonical.indicator.datetime", "/com/canonical/indicator/datetime", "org.gtk.Actions", "Describe", GLib.Variant("(s)", ("desktop-header",)), None, 1, 300).unpack()
        l = r[0][2][0].get("label")
    except GLib.Error:
        l = None
    if l != last:
        print("  +%.2f s %s" % (time.time() - t0, l)); last = l
    time.sleep(0.02)
P
