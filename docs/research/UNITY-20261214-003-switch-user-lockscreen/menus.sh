#!/bin/bash
# menus.sh - UNITY-20261214-003 on target2 (as mike over ssh): what mike's indicator-session-service exports. For its
# profiles (desktop, desktop_lockscreen, greeter, lockscreen) prints the menu item labels and actions, and for the actions
# switch-to-screensaver, switch-to-greeter and switch-to-guest whether they are enabled. Also the service's PID, its
# bus name owner, and which processes hold org.gnome.ScreenSaver and org.freedesktop.ScreenSaver.
set -u
export XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus LC_ALL=C
echo "== menus $(date -u +%FT%TZ) boot $(uptime -s)"
B=com.canonical.indicator.session; O=/com/canonical/indicator/session
echo "  service MainPID $(systemctl --user show -p MainPID --value indicator-session.service), owner of $B: $(gdbus call --session -d org.freedesktop.DBus -o /org/freedesktop/DBus -m org.freedesktop.DBus.GetConnectionUnixProcessID $B 2>&1)"
for n in org.gnome.ScreenSaver org.freedesktop.ScreenSaver; do
  p=$(gdbus call --session -d org.freedesktop.DBus -o /org/freedesktop/DBus -m org.freedesktop.DBus.GetConnectionUnixProcessID $n 2>/dev/null | grep -o '[0-9]\+' | tail -1)
  echo "  $n: pid ${p:-none} $( [ -n "$p" ] && ps -o comm= -p $p)"
done
for prof in desktop desktop_lockscreen greeter lockscreen; do
  echo "  -- profile $prof"
  gdbus call --session -d $B -o $O/$prof -m org.gtk.Menus.Start '[0,1,2,3,4,5,6,7,8,9]' 2>&1 \
    | grep -oE "'(label|action)': <'[^']*'>" | sed 's/^/     /' | paste -sd' ' | fold -w 200 | sed 's/^/    /'
  gdbus call --session -d $B -o $O/$prof -m org.gtk.Menus.End '[0,1,2,3,4,5,6,7,8,9]' > /dev/null 2>&1
done
echo "  -- actions"
gdbus call --session -d $B -o $O -m org.gtk.Actions.DescribeAll 2>&1 | grep -oE "'switch-to-[a-z-]+': \([^)]*\)" | sed 's/^/    /'
