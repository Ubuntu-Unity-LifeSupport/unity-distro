#!/bin/bash
# ascap.sh TAG - UNITY-20261202-005/-004 on target as mike: for every autostart entry (user, gnome/autostart, /etc/xdg
# with xdg-unity), its unit state, the processes running its program, who started them (cgroup) and when, in seconds
# after graphical-session.target became active. Also versions, the drop-ins and the session state.
set -u
TAG=${1:?tag}; OUT=$HOME/ascap/$TAG.txt; mkdir -p $HOME/ascap
cp=$(pgrep -u mike -x compiz | head -1)
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR|XDG_CURRENT_DESKTOP)=')
S=$(loginctl list-sessions --no-legend | awk '$3=="mike" && $4=="seat0" && $6=="user" {print $1}')
HZ=$(getconf CLK_TCK)
gst=$(systemctl --user show graphical-session.target -p ActiveEnterTimestampMonotonic --value)
{
echo "== $TAG $(date -u +%FT%T)Z cinnamon-session $(dpkg-query -W -f='${Version}' cinnamon-session) unity-session $(dpkg-query -W -f='${Version}' unity-session) uptime $(cut -d' ' -f1 /proc/uptime)s"
echo "session $S: VT $(cat /sys/class/tty/tty0/active) $(loginctl show-session $S -p Active -p LockedHint | tr '\n' ' ') XDG_CURRENT_DESKTOP=$XDG_CURRENT_DESKTOP"
echo "graphical-session.target active at $(echo "scale=2; $gst/1000000" | bc)s after boot"
echo "generator: $(ls /usr/lib/systemd/user-generators/ | tr '\n' ' ')"
echo "drop-ins: $(ls -d /run/user/$(id -u)/systemd/generator/app-*@autostart.service.d 2>/dev/null | xargs -rn1 basename | tr '\n' ' ')"
for f in $(ls ~/.config/autostart/*.desktop /usr/share/gnome/autostart/*.desktop /etc/xdg/xdg-unity/autostart/*.desktop /etc/xdg/autostart/*.desktop 2>/dev/null); do
  n=$(basename "$f" .desktop)
  unit="app-$(systemd-escape -- "$n")@autostart.service"
  us=$(systemctl --user show "$unit" -p LoadState -p ActiveState -p ConditionResult -p ExecMainStartTimestampMonotonic 2>/dev/null | tr '\n' ' ' | sed 's/LoadState=//;s/ActiveState=/act=/;s/ConditionResult=/cond=/;s/ExecMainStartTimestampMonotonic=/start=/')
  ex=$(grep -m1 '^Exec=' "$f" | cut -d= -f2- | awk '{print $1}'); prog=$(basename "${ex:-none}")
  procs=""
  for p in $(pgrep -u mike -f -- "[${prog:0:1}]${prog:1}" 2>/dev/null); do
    [ "$p" = "$$" ] && continue
    grep -q -- "$prog" /proc/$p/cmdline 2>/dev/null || continue
    st=$(awk '{print $22}' /proc/$p/stat); t=$(echo "scale=2; $st/$HZ - $gst/1000000" | bc)
    cg=$(sed 's#.*/##' /proc/$p/cgroup | head -1)
    procs="$procs pid=$p t=+${t}s cg=$cg;"
  done
  echo "$f | $us | prog=$prog |$procs"
done
echo "XSMP clients: $(gdbus call --session -d org.gnome.SessionManager -o /org/gnome/SessionManager -m org.gnome.SessionManager.GetClients 2>/dev/null | grep -o "Client[0-9]*" | wc -l)"
for c in $(gdbus call --session -d org.gnome.SessionManager -o /org/gnome/SessionManager -m org.gnome.SessionManager.GetClients 2>/dev/null | grep -o "/org/gnome/SessionManager/Client[0-9]*"); do
  echo "  $c app=$(gdbus call --session -d org.gnome.SessionManager -o $c -m org.gnome.SessionManager.Client.GetAppId 2>/dev/null) pid=$(gdbus call --session -d org.gnome.SessionManager -o $c -m org.gnome.SessionManager.Client.GetUnixProcessId 2>/dev/null)"
done
} > $OUT 2>&1
cat $OUT
