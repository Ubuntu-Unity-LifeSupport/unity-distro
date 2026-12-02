#!/usr/bin/python3
# dbus-refuse.py DELAY - UNITY-20261017-003 case 2 (D-Bus): an ordinary session client registered with
# org.gnome.SessionManager.RegisterClient, which answers QueryEndSession DELAY seconds later with
# EndSessionResponse(is_ok=False, reason), as an application with unsaved work does. EndSession is answered at once
# with is_ok=True; Stop exits. Every event is printed.
import sys
import time
from gi.repository import Gio, GLib

t0 = time.monotonic()


def say(what):
    print("%8.2f s  %s" % (time.monotonic() - t0, what), flush=True)


delay = float(sys.argv[1]) if len(sys.argv) > 1 else 0
bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
path = bus.call_sync("org.gnome.SessionManager", "/org/gnome/SessionManager", "org.gnome.SessionManager",
                     "RegisterClient", GLib.Variant("(ss)", ("b003-dbus-refuse", "")), None,
                     Gio.DBusCallFlags.NONE, -1, None).unpack()[0]
say("registered as %s (bus name %s)" % (path, bus.get_unique_name()))
loop = GLib.MainLoop()


def respond(ok, reason):
    bus.call_sync("org.gnome.SessionManager", path, "org.gnome.SessionManager.ClientPrivate", "EndSessionResponse",
                  GLib.Variant("(bs)", (ok, reason)), None, Gio.DBusCallFlags.NONE, -1, None)
    say("EndSessionResponse(%s, %r)" % (ok, reason))
    return False


def on_signal(conn, sender, obj, iface, name, params):
    say("%s %s" % (name, params))
    if name == "QueryEndSession":
        GLib.timeout_add(int(delay * 1000), respond, False, "UNITY-20261017-003 test: unsaved work")
    elif name == "EndSession":
        respond(True, "")
    elif name == "CancelEndSession":
        pass
    elif name == "Stop":
        loop.quit()


bus.signal_subscribe("org.gnome.SessionManager", "org.gnome.SessionManager.ClientPrivate", None, path, None,
                     Gio.DBusSignalFlags.NONE, on_signal)
loop.run()
say("exit")
