#!/bin/bash
# UNITY-20261219-001: deterministic condition by ordinary administration, no crafted input: stop accounts-daemon in a
# running session (runtime mask while the event lasts, as activation is refused during shutdown), confirm indicator-session-service survives that alone, then log out through the session manager.
TAG=$1
P=$(ps -C indicator-sessi -o pid= | tr -d ' ')
echo "indicator pid $P exe $(readlink /proc/$P/exe); deleted maps: $(grep -c '(deleted)' /proc/$P/maps)"
logger -t a-1219 "EVENT $TAG logout start"
sudo systemctl mask --runtime accounts-daemon.service
sudo systemctl stop accounts-daemon.service
echo "accounts-daemon: $(systemctl is-active accounts-daemon.service)"
sleep 5
echo "after 5 s: indicator pid $(ps -C indicator-sessi -o pid= | tr -d ' ') (was $P), accounts-daemon $(systemctl is-active accounts-daemon.service)"
export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus
timeout 10 gdbus call --session --dest org.gnome.SessionManager --object-path /org/gnome/SessionManager --method org.gnome.SessionManager.Logout 1
echo "logout requested rc=$?"
for i in $(seq 1 30); do loginctl list-sessions --no-legend | grep -q "seat0 .* user " || break; sleep 1; done
sleep 3
sudo systemctl unmask --runtime accounts-daemon.service
echo "after logout: seat0 user session gone after ${i}s; unmasked; accounts-daemon $(systemctl is-active accounts-daemon.service); indicator pid now: $(ps -C indicator-sessi -o pid= | tr -d ' ')"
