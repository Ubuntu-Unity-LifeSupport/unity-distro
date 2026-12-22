#!/bin/bash
# upgrade.sh - UNITY-20261202-005/-004 on target as mike: in a session running +unity12, install cinnamon-session and
# unity-session +unity13, reload the user manager, and check: no second instance of the moved programs; a crash of
# nemo-desktop during the window (its unit's restart is skipped by the new condition).
set -u
OUT=$HOME/ascap/upgrade.txt
cp=$(pgrep -u mike -x compiz | head -1)
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=')
procs() { local prog=$1 out="" p
  for p in $(pgrep -u mike -f -- "[${prog:0:1}]${prog:1}"); do
    grep -q -- "$prog" /proc/$p/cmdline 2>/dev/null || continue
    case "$(sed 's#.*/##' /proc/$p/cgroup)" in session-*.scope) continue ;; esac
    out="$out $p($(sed 's#.*/##' /proc/$p/cgroup))"
  done
  echo "${out:- none}"; }
snap() { for prog in nemo-desktop notify-osd onboard a11y-profile-manager-indicator unity-indicator-appearance indicator-application-service; do echo "  $prog:$(procs $prog)"; done; }
NEMO="app-nemo\\x2dunity\\x2dautostart@autostart.service"
{
echo "== upgrade $(date -u +%FT%T)Z before: cinnamon-session $(dpkg-query -W -f='${Version}' cinnamon-session) unity-session $(dpkg-query -W -f='${Version}' unity-session)"
snap
echo 2020 | sudo -S dpkg -i $HOME/u13debs/cinnamon-session_6.4.2-1+unity13_amd64.deb $HOME/u13debs/cinnamon-session-common_6.4.2-1+unity13_all.deb $HOME/u13debs/unity-session_49.4+unity13_all.deb 2>&1 | grep -cE "Настраивается|Setting up" | sed 's/^/configured packages: /'
systemctl --user daemon-reload
sleep 3
echo "after install + daemon-reload: drop-ins $(ls /run/user/$(id -u)/systemd/generator/ 2>/dev/null | grep -c autostart)"
snap
echo "$NEMO: $(systemctl --user show "$NEMO" -p ActiveState -p MainPID -p NRestarts --value | tr '\n' ' ')"
P=$(systemctl --user show "$NEMO" -p MainPID --value)
kill -KILL $P; sleep 5
echo "after SIGKILL of nemo-desktop $P: $(systemctl --user show "$NEMO" -p ActiveState -p MainPID -p NRestarts -p ConditionResult --value | tr '\n' ' ')"
echo "  nemo-desktop:$(procs nemo-desktop)"
} > $OUT 2>&1
cat $OUT
