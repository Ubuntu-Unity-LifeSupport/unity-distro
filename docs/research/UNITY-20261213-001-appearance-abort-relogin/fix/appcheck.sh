#!/bin/bash
# appcheck.sh LABEL [SINCE] - UNITY-20261213-001 on target2 (as mike over ssh, sudo): unity-indicator-appearance after a
# (re)login. The unit's state and restarts, its processes with DISPLAY, the journal lines of its unit and of the
# process since SINCE (default: this boot) that show an abort or an X error, crash files in /var/crash, and the user
# manager's DISPLAY/XAUTHORITY against the seat0 session.
set -u
export XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus
U='app-unity\x2dindicator\x2dappearance@autostart.service'
SINCE=${2:-}
echo "== appcheck ${1:-} $(date -u +%FT%TZ) boot $(uptime -s), unity-session $(dpkg-query -W -f='${Version}' unity-session)"
S=$(loginctl list-sessions --no-legend | awk '$4=="seat0" && $3=="mike" && $6=="user"{print $1}')
echo "  seat0 session ${S:-none}: Display $([ -n "$S" ] && loginctl show-session $S -p Display --value); manager pid $(systemctl show user@1000.service -p MainPID --value) since $(systemctl show user@1000.service -p ActiveEnterTimestamp --value)"
echo "  manager $(systemctl --user show-environment | grep -E '^(DISPLAY|XAUTHORITY)=' | tr '\n' ' ')"
echo "  unit: $(systemctl --user show "$U" -p ActiveState -p SubState -p Result -p NRestarts -p ExecMainStatus -p ExecMainStartTimestamp | tr '\n' ' ')"
for p in $(pgrep -u mike -f '/usr/bin/unity-indicator-appearance'); do
  [ -r /proc/$p/environ ] && echo "  pid $p: $(tr '\0' '\n' < /proc/$p/environ | grep -E '^(DISPLAY|XAUTHORITY)=' | tr '\n' ' ')"
done
if [ -n "$SINCE" ]; then J="--since=$SINCE"; else J="-b"; fi
echo "  journal (unit and process) abort/X lines: $(journalctl --user $J --no-pager -o cat -u "$U" 2>/dev/null | grep -ciE 'ABRT|dumped|Aborted|core|cannot open display|Authorization required|Gdk-|Gtk-WARNING')"
journalctl --user $J --no-pager -o short-precise -u "$U" 2>/dev/null | grep -iE 'ABRT|dumped|Aborted|core|cannot open display|Authorization required|Gdk-|Gtk-WARNING|Main process exited|Failed with result' | cut -c1-200 | tail -8 | sed 's/^/    /'
sudo journalctl $J --no-pager -o short-precise 2>/dev/null | grep -iE 'unity-indicator-appearance.*(ABRT|dumped|Aborted|core)|apport.*appearance' | cut -c1-200 | tail -4 | sed 's/^/    sys: /'
echo "  /var/crash: $(ls /var/crash 2>/dev/null | grep -i appearance | tr '\n' ' ')"
