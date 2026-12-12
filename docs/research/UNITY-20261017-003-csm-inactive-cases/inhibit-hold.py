#!/usr/bin/python3
# inhibit-hold.py SECONDS [FLAGS] - UNITY-20261017-003 case 3: an application's logout inhibitor, as a file copy or a disc
# burner takes one. org.gnome.SessionManager.Inhibit(app_id, toplevel_xid 0, reason, flags FLAGS, default 1 = logout; 4 = suspend), held for
# SECONDS (the inhibitor goes when this process's bus name goes), then Uninhibit. Every event is printed.
import sys
import time
from gi.repository import Gio, GLib

t0 = time.monotonic()


def say(what):
    print("%8.2f s  %s" % (time.monotonic() - t0, what), flush=True)


hold = int(sys.argv[1]) if len(sys.argv) > 1 else 300
flags = int(sys.argv[2]) if len(sys.argv) > 2 else 1
bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
sm = Gio.DBusProxy.new_sync(bus, Gio.DBusProxyFlags.NONE, None, "org.gnome.SessionManager",
                            "/org/gnome/SessionManager", "org.gnome.SessionManager", None)
cookie = sm.call_sync("Inhibit", GLib.Variant("(susu)", ("b003-inhibit-hold", 0, "UNITY-20261017-003 test", flags)),
                      Gio.DBusCallFlags.NONE, -1, None).unpack()[0]
say("Inhibit(flags %d) cookie %u" % (flags, cookie))
loop = GLib.MainLoop()


def done():
    try:
        sm.call_sync("Uninhibit", GLib.Variant("(u)", (cookie,)), Gio.DBusCallFlags.NONE, -1, None)
        say("Uninhibit")
    except GLib.Error as e:
        say("Uninhibit failed: %s" % e.message)
    loop.quit()


GLib.timeout_add_seconds(hold, done)
loop.run()
