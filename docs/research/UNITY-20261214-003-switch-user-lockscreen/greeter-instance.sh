#!/bin/bash
# greeter-instance.sh - UNITY-20261214-003 on target2 (as mike over ssh), while the session is locked by light-locker
# and LightDM's greeter is up: the lightdm user's (uid 109) indicator-session-service, if any - its unit, environment,
# and what logind's session/auto gives a process of that user manager (Id, Class, Seat, User). Read-only.
set -u
export LC_ALL=C
echo "== greeter instance $(date -u +%FT%TZ) boot $(uptime -s); greeter-session $(lightdm --show-config 2>&1 | awk -F= '/greeter-session/{print $2}')"
loginctl list-sessions --no-legend | sed 's/^/  /'
ps -u lightdm -o pid,args | grep -E '[i]ndicator|[g]reeter' | sed 's/^/  /'
for p in $(ps -u lightdm -o pid=,args= | awk '/[i]ndicator-session-service/{print $1}'); do
  echo "  indicator-session-service pid $p cgroup $(cat /proc/$p/cgroup)"
  echo "    env: $(sudo cat /proc/$p/environ | tr '\0' '\n' | grep -E '^XDG_(SEAT|SEAT_PATH|SESSION_ID|SESSION_CLASS)=' | tr '\n' ' ')"
done
R=/run/user/109
if sudo test -S $R/bus; then
  sudo -u lightdm env XDG_RUNTIME_DIR=$R DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus systemd-run --user --wait --pipe -q sh -c '
    for p in Id Class Seat User; do echo "    session/auto $p: $(busctl get-property org.freedesktop.login1 /org/freedesktop/login1/session/auto org.freedesktop.login1.Session $p 2>&1)"; done
    echo "    user/self Display: $(busctl get-property org.freedesktop.login1 /org/freedesktop/login1/user/self org.freedesktop.login1.User Display 2>&1)"' 2>&1
else echo "  no user bus for lightdm"; fi
if sudo test -S $R/bus; then
  echo "  greeter instance menus and actions:"
  sudo -u lightdm env DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus gdbus call --session -d com.canonical.indicator.session -o /com/canonical/indicator/session/greeter -m org.gtk.Menus.Start '[0,1,2,3]' 2>&1 | grep -oE "'(label|action)': <'[^']*'>" | paste -sd' ' | sed 's/^/    greeter profile: /'
  sudo -u lightdm env DBUS_SESSION_BUS_ADDRESS=unix:path=$R/bus gdbus call --session -d com.canonical.indicator.session -o /com/canonical/indicator/session -m org.gtk.Actions.DescribeAll 2>&1 | grep -oE "'switch-to-[a-z-]+': \([^)]*\)" | sed 's/^/    /'
fi
