import gi, sys
gi.require_version("Gtk","3.0")
from gi.repository import Gtk, GLib
w=Gtk.Window(title="film"); w.fullscreen(); w.add(Gtk.Label(label="ФИЛЬМ НА ВЕСЬ ЭКРАН")); w.show_all()
e=Gtk.CssProvider(); e.load_from_data(b"window{background:#003300}label{color:#fff;font-size:40px}"); Gtk.StyleContext.add_provider_for_screen(w.get_screen(),e,800)
GLib.timeout_add_seconds(int(sys.argv[1]),Gtk.main_quit); Gtk.main()
