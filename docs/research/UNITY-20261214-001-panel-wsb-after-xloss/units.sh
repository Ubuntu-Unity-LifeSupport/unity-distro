#!/bin/bash
# units.sh - UNITY-20261214-001 on target2 (as mike over ssh, inside a running session): read-only facts about the
# user units the logout stop waits for. Changes nothing.
set -u
cp=$(pgrep -x compiz | head -1)
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=')
echo "== $(date -u +%FT%TZ), boot $(uptime -s); $(dpkg-query -W -f='unity-session ${Version}, ' unity-session)$(dpkg-query -W -f='lightdm ${Version}, ' lightdm)$(dpkg-query -W -f='ibus ${Version}' ibus)"
echo "-- active session targets"
systemctl --user list-units --no-legend --type=target | grep -i -E "session|unity|graphical" | sed 's/^/  /'
echo "-- units PartOf/BindsTo graphical-session.target, with stop settings"
for u in $(systemctl --user list-units --no-legend --all --type=service,socket,scope | awk '{print $1}' | sed 's/^●//'); do
  p=$(systemctl --user show -p PartOf --value "$u"); b=$(systemctl --user show -p BindsTo --value "$u")
  case " $p $b " in
    *graphical-session*)
      printf '  %s: %s | PartOf=%s BindsTo=%s | KillMode=%s TimeoutStopUSec=%s ExecStop=%s | After has pre: %s\n' "$u" \
        "$(systemctl --user show -p ActiveState --value "$u")" "$p" "$b" \
        "$(systemctl --user show -p KillMode --value "$u")" "$(systemctl --user show -p TimeoutStopUSec --value "$u")" \
        "$(systemctl --user show -p ExecStop --value "$u" | cut -c1-60)" \
        "$(systemctl --user show -p After --value "$u" | grep -c graphical-session-pre)"
      ;;
  esac
done
echo "-- graphical-session-pre.target: wanted/required by, and who is ordered after it"
systemctl --user show -p WantedBy -p RequiredBy -p BoundBy -p Before graphical-session-pre.target | sed 's/^/  /'
echo "-- ibus processes and their units"
ps -eo pid,ppid,args | grep -E '[i]bus' | while read pid ppid args; do echo "  $pid ($ppid) $(cut -c1-90 <<< "$args") | $(sed -n 's/^0:://p' /proc/$pid/cgroup)"; done
echo "-- the session scope"
loginctl list-sessions --no-legend | sed 's/^/  /'
