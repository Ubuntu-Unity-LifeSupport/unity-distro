# GTK menu bar whose items are hidden, renamed and widened in place: python3 bar2.py ; one step per line on stdin
import gi,sys,threading
gi.require_version('Gtk','3.0'); from gi.repository import Gtk,GLib
w=Gtk.Window(title='CENTERED TITLE OF THE TEST WINDOW'); w.set_default_size(900,400); b=Gtk.Box(orientation=1); w.add(b); m=Gtk.MenuBar(); b.pack_start(m,False,False,0); I=[]
for n in ['Filewide','Editwide','Viewwide','Photowide','Tagswide','Helpwide']:
    i=Gtk.MenuItem(label=n); s=Gtk.Menu(); s.append(Gtk.MenuItem(label='Item')); i.set_submenu(s); m.append(i); I.append(i)
w.connect('destroy',Gtk.main_quit); w.show_all()
S={'hide':lambda:I[1].hide(),'show':lambda:I[1].show(),'rename':lambda:I[2].set_label('V'),'widen':lambda:I[2].set_label('Viewwide much longer than before'),'close':w.destroy}
def rd():
    for l in sys.stdin: GLib.idle_add(lambda k=l.strip():(S[k](),False)[1])
threading.Thread(target=rd,daemon=True).start(); Gtk.main()
