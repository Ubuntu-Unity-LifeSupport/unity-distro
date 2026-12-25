#!/bin/bash
# idle.sh TAG - test machine, as mike, session open and unlocked (UNITY-20261225-004, a look at the lock since the
# package is unity): one lock by idleness. A key is pressed (Escape, on the uinput keyboard) so that the idle time
# starts at a known moment, then the idle delay is set to 20 s for the test; LockedHint and the active VT are read
# every second. After the lock: 6 s wait, the password is typed, and the session is watched for 45 s. The idle delay
# is put back to the value found.
cd ~/p4; export LC_ALL=C DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus
I=$(loginctl list-sessions --no-legend | awk '$3=="mike" && $4=="seat0"{print $1}'); D0=$(gsettings get org.gnome.desktop.session idle-delay)
st() { echo "LockedHint $(loginctl show-session $I -p LockedHint --value), VT $(cat /sys/class/tty/tty0/active)"; }
echo "$1 unity $(dpkg-query -W -f '${Version}' unity); idle-delay found $D0, lock-delay $(gsettings get org.gnome.desktop.screensaver lock-delay); $(st)"
python3 kb.py key esc; t0=$(date +%s); gsettings set org.gnome.desktop.session idle-delay 20
echo "  last key and idle-delay 20 s at $(date -u +%T)"
for i in $(seq 120); do sleep 1; if [ "$(loginctl show-session $I -p LockedHint --value)" = yes ]; then echo "  locked $(( $(date +%s) - t0 )) s after the last key: $(st)"; break; fi; done
sleep 2; echo "  2 s later: $(st)"
gsettings set org.gnome.desktop.session idle-delay "${D0#uint32 }"; sleep 4
python3 kb.py key type:2020 enter; sleep 7; echo "  after typing the password: $(st)"
if [ "$(loginctl show-session $I -p LockedHint --value)" = yes ]; then sleep 5; python3 kb.py key type:2020 enter; sleep 7; echo "  typed again: $(st)"; fi
sleep 45; echo "  45 s later: $(st), IdleHint $(loginctl show-session $I -p IdleHint --value), idle-delay $(gsettings get org.gnome.desktop.session idle-delay)"
