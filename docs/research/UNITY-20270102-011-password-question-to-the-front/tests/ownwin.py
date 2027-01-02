#!/usr/bin/env python3
# ownwin.py - target: an ordinary GTK program that mounts the test drive as the launcher does; which windows appear DURING the handling of "ask-password" of this very operation; another dialog of the program is open and one more opens beside it
import gi, sys
gi.require_version('Gtk', '3.0')
from gi.repository import Gtk, Gio, GLib
before = set(); pw = iter(['wrong', None])
def tops(): return set(Gtk.Window.list_toplevels())
def pre(op, *a): global before; before = tops(); print('before:', len(before), flush=True)
def post(op, *a):
    new = tops() - before
    print('created in the handling:', [(type(w).__name__, w.get_visible(), w.get_title()) for w in new], 'is-showing', op.is_showing(), flush=True)
    for w in new: w.set_title('P9 title'); op.w = w
    GLib.timeout_add(1500, answer, op)
def answer(op):
    p = next(pw)
    vis = op.w.get_visible()
    if p is None: print('visible', vis, '-> cancel', flush=True); op.w.response(Gtk.ResponseType.CANCEL); return False
    def entry(c):
        if isinstance(c, Gtk.Entry): return c
        if isinstance(c, Gtk.Container):
            for k in c.get_children():
                e = entry(k)
                if e: return e
    entry(op.w).set_text(p); print('visible', vis, '-> password given', flush=True); op.w.response(Gtk.ResponseType.OK); return False
def done(v, r, op):
    try: v.mount_finish(r); print('mounted')
    except GLib.Error as e: print('ended:', e.domain, e.code, '; window visible afterwards:', op.w.get_visible(), flush=True)
    global runs; runs -= 1
    go() if runs else Gtk.main_quit()
def go():
    v = [v for v in Gio.VolumeMonitor.get().get_volumes() if not v.get_mount() and 'VBOX' not in v.get_name()][0]
    op = Gtk.MountOperation.new(None); op.connect('ask-password', pre); op.connect_after('ask-password', post)
    print('mounting', v.get_name(), flush=True); v.mount(0, op, None, done, op)
runs = 2
other = Gtk.MessageDialog(text='another dialog of the same program'); other.show()
GLib.idle_add(go); GLib.timeout_add_seconds(40, Gtk.main_quit); Gtk.main()
