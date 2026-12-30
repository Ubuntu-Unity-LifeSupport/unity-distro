#!/bin/bash
# clicks.sh - target, as mike: does a dialog take clicks while messages with buttons are open? A modal dialog without a parent (as apport's) opens without the focus
export LC_ALL=C DISPLAY=:0 XAUTHORITY=/home/mike/.Xauthority
m() { echo 2020 | sudo -S -p "" python3 ~/p4/mouse.py "$1" "$2"; sleep 1; }
act() { w=$(xprop -root _NET_ACTIVE_WINDOW | sed "s/.*# //"); echo "$1: active $(xprop -id "$w" WM_CLASS 2>/dev/null | cut -d= -f2)"; }
cat > /tmp/dlg.py <<'P'
import gi, sys, time
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk, GLib
t0 = time.time()
d = Gtk.Dialog(title="dialog", modal=True); d.set_default_size(300, 160); d.set_position(Gtk.WindowPosition.CENTER)
if sys.argv[1] == "nofocus": d.set_focus_on_map(False)
c = Gtk.CheckButton(label="check"); d.get_content_area().pack_start(c, True, True, 20)
c.connect("toggled", lambda b: print("%.1f toggled" % (time.time() - t0), flush=True))
d.show_all(); GLib.timeout_add_seconds(28, Gtk.main_quit); Gtk.main()
P
for how in focus nofocus; do for when in before after; do
  m 900 700; m 900 700
  if [ $when = before ]; then nohup bash ~/p4/s.sh python3 /tmp/dlg.py $how > /tmp/dlg.out 2>&1 < /dev/null & sleep 3; fi
  nohup bash ~/p4/s.sh python3 ~/p4/notif.py 14 "One:first:a=Yes,b=No" "Two:second:a=Yes" "Plain:bubble:" > /dev/null 2>&1 < /dev/null & sleep 3
  if [ $when = after ]; then nohup bash ~/p4/s.sh python3 /tmp/dlg.py $how > /tmp/dlg.out 2>&1 < /dev/null & sleep 3; fi
  echo "== dialog $how, opened $when the messages"; act "before the click"
  g=$(xwininfo -name dialog | awk '/Absolute upper-left X/{x=$NF} /Absolute upper-left Y/{y=$NF} /Width/{w=$NF} /Height/{h=$NF} END{print x, y, w, h}'); set -- $g
  x=$(($1 + 30)); y=$(($2 + $4 / 2)); m $x $y; act "click 1 at $x,$y"; m $x $y; act "click 2"; echo "   $(cat /tmp/dlg.out | xargs)"
  sleep 12; systemctl --user restart "app-notify\x2dosd\x2dunity@autostart.service"; sleep 8
done; done
