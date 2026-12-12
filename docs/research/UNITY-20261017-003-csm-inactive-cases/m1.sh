#!/bin/bash
# m1.sh TAG - UNITY-20261017-003 part 2, measurement M1 (DESIGN round 6, "the gate"): what logind's CanPowerOff and
# CanReboot answer to a process of mike's user manager (where cinnamon-session runs, outside any logind session), in
# front and switched away, with and without cinnamon-session's own sleep:shutdown lock (taken while an application
# holds a suspend inhibitor, flags 4). Run as root from a transient timer started over ssh
# (`sudo systemd-run --on-active=90 /home/mike/p1/m1.sh TAG`); for the "no other session" run the ssh session is
# closed before it fires, for the "yes" baseline an ssh session of mike's is kept open. Output: /var/tmp/m1-TAG.txt.
set -u
O=/var/tmp/m1-$1.txt
exec >> $O 2>&1
up() { cut -d' ' -f1 /proc/uptime; }
asmike() { systemd-run --machine=mike@.host --user --quiet --wait --pipe "$@"; }
can() {
  echo "  [$(up)] $1"
  echo "    mike: $(loginctl show-user mike -p State -p Sessions --value | xargs)"
  loginctl list-sessions --no-legend | sed 's/^/    /'
  systemd-inhibit --list --no-legend 2>/dev/null | grep -E 'sleep|shutdown' | sed 's/^/    inhibitor: /'
  for m in CanPowerOff CanReboot; do
    echo "    $m: $(asmike busctl call org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager $m 2>&1)"
  done
}
echo "== m1 $1 at $(date -u +%FT%TZ), boot $(uptime -s)"
cp=$(pgrep -x compiz | head -1)
env_args=$(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=' | xargs)
SID=$(loginctl show-user mike -p Display --value)
can "A: in front, no lock"
systemd-run --machine=mike@.host --user --quiet --unit=m1-inhibit-$1 python3 /home/mike/p1/inhibit-hold.py 60 4
sleep 4
can "B: in front, an application's suspend inhibitor (csm's lock expected)"
setpriv --reuid=1000 --regid=1000 --init-groups env $env_args XDG_SEAT_PATH=/org/freedesktop/DisplayManager/Seat0 dm-tool switch-to-greeter
sleep 8
can "C: switched away, lock held"
sleep 50
can "D: switched away, inhibitor released"
loginctl activate $SID
sleep 3
can "E: activated again"
echo "== end"
