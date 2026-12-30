import gi,sys
gi.require_version('Gtk','3.0')
from gi.repository import Gtk,Gio,GLib
def bar(names):
    m=Gio.Menu()
    for n in names:
        s=Gio.Menu(); s.append('Item','app.x'); m.append_submenu(n,s)
    return m
WIDE=['Filewide','Editwide','Viewwide','Photowide','Tagswide','Helpwide']
class A(Gtk.Application):
    def __init__(s): super().__init__(application_id='org.test.MenuBar')
    def do_startup(s):
        Gtk.Application.do_startup(s); a=Gio.SimpleAction.new('x',None); s.add_action(a)
        s.m=bar(WIDE); s.set_menubar(s.m)
    def do_activate(s):
        w=Gtk.ApplicationWindow(application=s,title='CENTERED TITLE OF THE TEST WINDOW'); w.set_default_size(900,400); w.show_all()
        GLib.timeout_add_seconds(int(sys.argv[1]),s.narrow)
    def narrow(s):
        while s.m.get_n_items()>2: s.m.remove(s.m.get_n_items()-1)
        print('narrow',flush=True); return False
A().run([])
