#!/bin/bash
# relogin.sh - test machine, as mike over ssh (UNITY-20261225-004): end the session, wait for the login screen, type the
# password on the uinput keyboard (keyd.py), wait for the new session; the password is typed a second time if no
# session came up in 15 s. Prints the new session and what compiz has mapped of unity.
cd ~/p4; export LC_ALL=C DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus
sess() { loginctl list-sessions --no-legend | awk '$3=="mike" && $4=="seat0"{print $1}'; }
I=$(sess); [ -n "$I" ] || { echo "no session to end"; }
[ -z "$I" ] || gdbus call --session --dest org.gnome.SessionManager --object-path /org/gnome/SessionManager --method org.gnome.SessionManager.Logout 1 >/dev/null
for i in $(seq 300); do [ -z "$I" ] && break; loginctl show-session "$I" >/dev/null 2>&1 || break; sleep 0.1; done
for i in $(seq 100); do loginctl list-sessions --no-legend | grep -q "lightdm.*greeter" && break; sleep 0.2; done
for try in 1 2; do
  sleep 8; python3 kb.py key type:2020 enter
  for i in $(seq 75); do [ -n "$(sess)" ] && pidof compiz >/dev/null && break; sleep 0.2; done
  [ -n "$(sess)" ] && break; echo "  no session after the password (attempt $try)"
done
sleep 14
C=$(pidof compiz)
echo "$(date -u +%FT%TZ) new session $(sess); unity $(dpkg-query -W -f '${Version}' unity); compiz pid $C age $(ps -o etimes= -p $C) s; libunityshell mapped from $(grep -m1 -o '/usr/lib[^ ]*libunityshell.so[^ ]*' /proc/$C/maps), deleted mappings $(grep -c '(deleted)' /proc/$C/maps | tr -d '\n') (of which .so: $(grep '(deleted)' /proc/$C/maps | grep -c '\.so'))"
