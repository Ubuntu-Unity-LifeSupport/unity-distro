#!/usr/bin/python3
# kb.py - test machine, as mike (UNITY-20261223-014, reused for UNITY-20261225-003): helpers for the keyboard rows. Read-only observers plus "key".
#   kb.py key TOKENS...     send through keyd.py (uinput keyboard)       kb.py group        active XKB group and its layout
#   kb.py clip              text of the CLIPBOARD selection               kb.py setclip TEXT own the clipboard with TEXT (stays 60 s)
#   kb.py wins              titles of the client windows, active one first
#   kb.py shot NAME         gnome-screenshot to ~/p14/NAME.png
import ctypes, os, subprocess, sys, time
os.environ.setdefault('DISPLAY', ':0'); os.environ.setdefault('XAUTHORITY', '/home/mike/.Xauthority')
os.environ.setdefault('DBUS_SESSION_BUS_ADDRESS', 'unix:path=/run/user/1000/bus')
D = '/home/mike/p3'
def key(*toks):
    with open('/run/p3/in', 'w') as f: f.write(' '.join(toks) + '\n')
    with open('/run/p3/out') as f: r = f.read().strip()
    if r != 'ok': raise SystemExit('keyd: ' + r)
def group():
    X = ctypes.CDLL('libX11.so.6'); X.XOpenDisplay.restype = ctypes.c_void_p
    d = X.XOpenDisplay(None); buf = ctypes.create_string_buffer(64)
    X.XkbGetState(ctypes.c_void_p(d), 0x100, buf); X.XCloseDisplay(ctypes.c_void_p(d))
    g = buf.raw[0]
    lay = subprocess.run(['setxkbmap', '-query'], capture_output=True, text=True).stdout
    lays = [l.split()[1] for l in lay.splitlines() if l.startswith('layout')][0].split(',')
    return g, (lays[g] if g < len(lays) else '?'), ','.join(lays)
def gtk():
    import gi; gi.require_version('Gtk', '3.0'); gi.require_version('Gdk', '3.0')
    from gi.repository import Gtk, Gdk, GLib
    return Gtk, Gdk, GLib
def clip():
    r = subprocess.run([sys.executable, '/home/mike/p3/kb.py', 'readclip'], capture_output=True, text=True).stdout
    return r[:-1] if r.endswith('\n') else r
def readclip():
    Gtk, Gdk, GLib = gtk(); c = Gtk.Clipboard.get(Gdk.SELECTION_CLIPBOARD); t = c.wait_for_text(); print(t if t is not None else '<none>')
def setclip(text):
    subprocess.Popen([sys.executable, '/home/mike/p3/kb.py', 'serveclip', text], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    time.sleep(0.6)
def serveclip(text):
    Gtk, Gdk, GLib = gtk(); c = Gtk.Clipboard.get(Gdk.SELECTION_CLIPBOARD); c.set_text(text, -1)
    c.connect('owner-change', lambda *a: Gtk.main_quit() if not c.wait_is_text_available() or c.wait_for_text() != text else None)
    GLib.timeout_add_seconds(60, Gtk.main_quit); Gtk.main()
def prop(win, name):
    o = subprocess.run(['xprop', '-id', win, name], capture_output=True, text=True, errors='replace').stdout
    return o.split('=', 1)[1].strip() if '=' in o else ''
def wins():
    o = subprocess.run(['xprop', '-root', '_NET_ACTIVE_WINDOW', '_NET_CLIENT_LIST_STACKING'], capture_output=True, text=True).stdout
    act = o.splitlines()[0].split()[-1]; ids = o.splitlines()[1].split('#')[1].replace(',', ' ').split()
    out = []
    for w in reversed(ids):
        t = prop(w, '_NET_WM_NAME') or prop(w, 'WM_NAME')
        out.append(('* ' if int(w, 16) == int(act, 16) else '  ') + t)
    return out
def shot(name):
    subprocess.run(['gnome-screenshot', '-f', '%s/%s.png' % (D, name)], capture_output=True)
if __name__ == '__main__':
    c = sys.argv[1]
    if c == 'key': key(*sys.argv[2:])
    elif c == 'group': print('group %d layout %s of %s' % group())
    elif c == 'clip': print(repr(clip()))
    elif c == 'readclip': readclip()
    elif c == 'setclip': setclip(sys.argv[2])
    elif c == 'serveclip': serveclip(sys.argv[2])
    elif c == 'wins': print('\n'.join(wins()))
    elif c == 'shot': shot(sys.argv[2])
