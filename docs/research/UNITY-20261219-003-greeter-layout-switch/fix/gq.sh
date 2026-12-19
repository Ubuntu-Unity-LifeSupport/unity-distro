#!/bin/bash
# gq.sh LABEL - UNITY-20261219-003 on target2 (as mike over ssh, sudo): the state of every LightDM X server and of the
# session. For each Xorg that LightDM started (its -auth file under /var/run/lightdm/root): display, VT, whether a
# greeter runs on it, xkb layouts/options (setxkbmap -query) and the active group (xkbgroup.py). Then the mike
# session's LockedHint and the active VT. Read-only.
set -u
echo "== gq ${1:-} $(date -u +%FT%TZ) boot $(uptime -s); unity-session $(dpkg-query -W -f='${Version}' unity-session)"
for a in $(sudo sh -c "ls -d /var/run/lightdm/root/:*"); do
  d=${a##*/}
  vt=$(ps -eo args | grep -E "^/usr/lib/xorg/Xorg .* $d " | grep -oE 'vt[0-9]+' | head -1)
  g=$(for p in $(pgrep -x lightdm-gtk-gre; pgrep -x unity-greeter); do sudo cat /proc/$p/environ 2>/dev/null | tr '\0' '\n' | grep -qx "DISPLAY=$d" && cat /proc/$p/comm; done | head -1)
  q=$(sudo env DISPLAY=$d XAUTHORITY=$a setxkbmap -query 2>/dev/null | awk '/layout|options/{printf "%s %s; ", $1, $2}')
  grp=$(sudo env DISPLAY=$d XAUTHORITY=$a python3 /home/mike/p1/xkbgroup.py 2>/dev/null)
  echo "  X $d ${vt:-?} greeter=${g:-none}: ${q:-no answer} ${grp}"
done
S=$(loginctl list-sessions --no-legend | awk '$4=="seat0" && $3=="mike" && $6=="user"{print $1}' | head -1)
echo "  mike session ${S:-none}: LockedHint $([ -n "$S" ] && loginctl show-session $S -p LockedHint --value), active VT $(cat /sys/class/tty/tty0/active)"
