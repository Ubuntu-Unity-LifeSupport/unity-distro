#!/bin/bash
# b003r3.sh - UNITY-20261017-003, DC round-2 finding 3: does logind/polkit authorize power-off/reboot for
# cinnamon-session's process when mike's session is inactive AND mike has no other session (no ssh)? Run as root from
# a transient systemd timer (`sudo systemd-run --on-active=90 /home/mike/b003/b003r3.sh`) started over ssh; the ssh
# session is closed before it fires, so only mike's graphical session (and his user manager) exist. Results go to
# /var/tmp/b003r3.txt (root), read back over ssh afterwards. Passive: pkcheck and loginctl only; the switch to the
# greeter and back is the same dm-tool / loginctl activate as before.
set -u
O=/var/tmp/b003r3.txt
exec >> $O 2>&1
up() { cut -d' ' -f1 /proc/uptime; }
state() {
  echo "  [$(up)] $1"
  echo "    mike: $(loginctl show-user mike -p State -p Display -p Sessions --value | xargs)"
  loginctl list-sessions --no-legend | sed 's/^/    /'
  for s in $(loginctl show-user mike -p Sessions --value); do
    echo "    session $s: $(loginctl show-session $s -p Class -p Type -p Remote -p Seat -p Active -p State --value 2>/dev/null | xargs)"
  done
  cs=$(pgrep -x -u 1000 cinnamon-sessio | head -1)
  for a in power-off reboot; do
    pkcheck --action-id org.freedesktop.login1.$a --process $cs > /dev/null 2>&1
    echo "    pkcheck login1.$a for cinnamon-session ($cs): rc=$?"
  done
}
echo "== b003r3 at $(date -u +%FT%TZ), boot $(uptime -s)"
state "start (mike's graphical session in front, no ssh)"
cp=$(pgrep -x compiz | head -1)
env_args=$(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=' | xargs)
runuser -u mike -- env $env_args XDG_SEAT_PATH=/org/freedesktop/DisplayManager/Seat0 dm-tool switch-to-greeter
sleep 10
state "switched to the greeter (mike's session inactive)"
loginctl activate $(loginctl show-user mike -p Display --value)
sleep 5
state "after loginctl activate"
echo "== end"
