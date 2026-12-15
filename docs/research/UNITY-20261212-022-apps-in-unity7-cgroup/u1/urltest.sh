#!/bin/bash
# urltest.sh TAG - UNITY-20261212-022, C's check of DashView.cpp:1301 (gtk_show_uri_on_window replaced by
# g_app_info_launch_default_for_uri with Unity's launch context), on target2 as mike over ssh. Creates test files and a
# test folder, adds them to the user's recent files (GtkRecentManager, which the dash's Files scope reads through
# zeitgeist), then for each one searches it in the dash and activates the first result with Return, the way a user
# does. Records which process opened it and in which unit, the journal lines of unity and the dash after each
# activation, and whether the dash closed. Cases: a text file (handler: LibreOffice Writer), a folder (nemo), a file with
# no handler (an unknown extension and binary content, so nothing claims it by content).
set -u
TAG=$1
cp=$(pgrep -u mike -x compiz | head -1)
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=')
D=$HOME/t022; mkdir -p "$D/t022folder"
echo "t022 text" > "$D/t022text.txt"; head -c 4096 /dev/urandom > "$D/t022none.zzqqxx"; printf '\x00\x01\x02' >> "$D/t022none.zzqqxx"
python3 - "$D" <<'EOF'
import sys, gi
gi.require_version('Gtk', '3.0')
from gi.repository import Gtk, GLib, Gio
d = sys.argv[1]
m = Gtk.RecentManager.get_default()
for f in ('t022text.txt', 't022none.zzqqxx', 't022folder'):
    m.add_item(Gio.File.new_for_path(d + '/' + f).get_uri())
GLib.timeout_add(1500, Gtk.main_quit); Gtk.main()
EOF
sleep 10
unit() { sed -n 's|^0::/user.slice/user-1000.slice/user@1000.service/||p' /proc/$1/cgroup 2>/dev/null | awk -F/ '{print $NF}'; }
echo "== urltest $TAG $(date -u +%FT%TZ): unity $(dpkg-query -W -f='${Version}' unity); compiz $cp"
for q in t022text t022folder t022none; do
  before=$(ps -u mike -o pid= | sort -n); since=$(date +%s)
  xdotool key super; sleep 2; xdotool type --delay 90 "$q"; sleep 5
  xdotool key Return; sleep 10
  echo "-- $q: active window '$(xdotool getactivewindow getwindowname 2>/dev/null)'"
  comm -13 <(echo "$before") <(ps -u mike -o pid= | sort -n) | while read -r p; do
    c=$(ps -o comm= -p "$p" 2>/dev/null | tr ' ' '_') || continue
    case $c in ps|sort|comm|sed|awk|tr|sleep|xdotool|bash|bwrap|glycin-image-rs|glycin-svg) continue;; esac
    echo "   new process $p $c in $(unit $p)"
  done
  journalctl --user -q --no-pager --since "@$since" -o cat | grep -i -E "unity|dash|launch|uri|open|handler" | grep -v -E "compiz \(core\)|Info: (Loading|Starting)" | head -6 | sed 's/^/   journal: /'
  xdotool key Escape; sleep 1
  for w in $(xdotool search --onlyvisible --name 't022|LibreOffice' 2>/dev/null); do xdotool windowclose "$w" 2>/dev/null; done
  sleep 3; pgrep -u mike -x soffice.bin > /dev/null && { pkill -u mike -x soffice.bin; sleep 3; }
done
