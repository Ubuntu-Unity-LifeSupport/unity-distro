#!/bin/bash
# many2.sh TAG - test machine, as mike, session open (UNITY-20261225-003): the keyboard indicator's own drawing path,
# many times, on the installed indicator, with the changes that make it draw again (the icon is cached per source, so a
# change of the current source does not redraw): icon theme changes, edits of the source list, GTK theme changes and
# restarts of the service, all while the icon theme has no layout icons (Adwaita). Reads PID, restarts counted by
# systemd, memory, the exported icon, core dumps and the journal. Restores everything at the end.
export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus LC_ALL=C XDG_CURRENT_DESKTOP=Unity:Unity7:ubuntu
S=org.gnome.desktop.input-sources; I=org.gnome.desktop.interface
K=$(gsettings get $S sources); a=$(date +%s); U=indicator-keyboard.service
st() { p=$(pidof indicator-keyboard-service); echo "pid $p rss $(awk '/VmRSS/{print $2}' /proc/$p/status) kB, NRestarts $(systemctl --user show $U -p NRestarts --value), result $(systemctl --user show $U -p Result --value); $(python3 /home/mike/p3/kdump.py 2>/dev/null | head -1 | cut -c1-110)"; }
echo "$1 indicator $(dpkg-query -W -f '${Version}' indicator-keyboard), gtk $(dpkg-query -W -f '${Version}' libgtk-3-0t64 2>/dev/null); start: $(st)"
gsettings set $I icon-theme Adwaita; gsettings set $S sources "[('xkb', 'us'), ('xkb', 'ru'), ('xkb', 'gb')]"; sleep 3
echo "  theme Adwaita, three layouts: $(st)"
for i in $(seq 30); do gsettings reset $I icon-theme; sleep 0.6; gsettings set $I icon-theme Adwaita; sleep 0.6; done; sleep 1
echo "  after 60 icon theme changes: $(st)"
for i in $(seq 15); do gsettings set $S sources "[('xkb', 'us'), ('xkb', 'ru')]"; sleep 0.6; gsettings set $S sources "[('xkb', 'us'), ('xkb', 'ru'), ('xkb', 'gb')]"; sleep 0.6; done; sleep 1
echo "  after 30 edits of the source list: $(st)"
for i in $(seq 10); do gsettings set $I gtk-theme Yaru; sleep 0.8; gsettings reset $I gtk-theme; sleep 0.8; done; sleep 1
echo "  after 20 GTK theme changes: $(st)"
for i in $(seq 10); do systemctl --user restart $U; sleep 1.5; python3 /home/mike/p3/kdump.py >/dev/null 2>&1; done; sleep 1
echo "  after 10 restarts of the service (by me, each followed by a read of the icon): $(st)"
gsettings reset $I icon-theme; gsettings reset $I gtk-theme; gsettings set $S sources "$K"; gsettings set $S current 0; sleep 2
echo "  restored: icon theme $(gsettings get $I icon-theme), gtk theme $(gsettings get $I gtk-theme), sources $(gsettings get $S sources); $(st)"
echo "  core dumps since the start: $(coredumpctl list --since @$a --no-pager 2>/dev/null | grep -c indicator-keyboard); crash files: $(ls /var/crash | wc -l)"
echo "  journal lines of the indicator since the start (warnings, criticals, signals):"
journalctl --no-pager -o cat --since @$a _UID=1000 | grep -iE 'indicator-keyboard' | grep -iE 'warn|critical|segfault|signal|core|assert|failed' | sed -E 's/[0-9]+/N/g' | sort | uniq -c | head -6 | cut -c1-170
