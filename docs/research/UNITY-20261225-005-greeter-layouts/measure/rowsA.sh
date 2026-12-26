#!/bin/bash
# rowsA.sh - builder (UNITY-20261225-005), measurement (a), test-only: unity-greeter as the greeter by a drop-in,
# LightDM restarted; the login screen row and the lock screen row with the user's sources us, ru; then the drop-in
# removed, LightDM restarted, sources put back, everything read back. Every remote step has a time limit.
cd /home/claude/work/a/1225-005 || exit 1
chk() { echo "-- step $1 $(date -u +%T)"; test ! -e /home/claude/coordinator/PAUSE || { echo "PAUSE file present, stopping before $1"; exit 3; }; }
DM='sudo systemctl restart lightdm; sleep 25; J=$(loginctl list-sessions --no-legend | awk "\$3==\"mike\" && \$4==\"seat0\"{print \$1}"); if [ -z "$J" ]; then echo "at the greeter after the restart: $(ps -eo args | grep -E "[g]reeter" | cut -d" " -f1 | sort -u | tr "\n" " ")"; cd ~/p4; python3 kb.py key type:2020 enter; for i in $(seq 150); do pidof compiz >/dev/null && break; sleep 0.2; done; sleep 12; else echo "session $J open after the restart (autologin)"; sleep 8; fi; loginctl list-sessions --no-legend | cut -c1-70; pidof compiz; ps -eo user,args | grep "[k]eyd.py" | cut -c1-60'
chk start; (cd /home/claude/unity-distro && python3 /home/claude/coordinator/tools/stackcmp.py target | tail -2 | head -1)
chk dropin; timeout 150 ssh target "touch ~/.dirty; sudo cp -a /etc/lightdm/lightdm.conf /root/lightdm.conf.before-1225-005 && sudo sha256sum /etc/lightdm/lightdm.conf /root/lightdm.conf.before-1225-005 && sudo sed -i 's/^greeter-session=lightdm-greeter$/greeter-session=unity-greeter/' /etc/lightdm/lightdm.conf; grep -n '^greeter-session' /etc/lightdm/lightdm.conf; $DM" 2>&1 | cut -c1-200
chk sources; timeout 60 ssh target 'export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus; gsettings set org.gnome.desktop.session idle-delay 0; gsettings set org.gnome.desktop.input-sources sources "[(\"xkb\", \"us\"), (\"xkb\", \"ru\")]"; sleep 3; gsettings get org.gnome.desktop.input-sources sources'
chk login-screen; timeout 300 ssh target 'bash ~/p4/greetrow5.sh a2' > rows/greeter-a2.txt 2>&1; cut -c1-420 rows/greeter-a2.txt
chk lock-screen; timeout 300 ssh target 'bash ~/p4/lockrow5.sh ka2 ru' > rows/lock-ka2.txt 2>&1; cut -c1-420 rows/lock-ka2.txt
chk restore; timeout 150 ssh target "sudo cp -a /root/lightdm.conf.before-1225-005 /etc/lightdm/lightdm.conf; sudo sha256sum /etc/lightdm/lightdm.conf /root/lightdm.conf.before-1225-005; grep -n '^greeter-session' /etc/lightdm/lightdm.conf; ls /etc/lightdm/lightdm.conf.d/; $DM" 2>&1 | cut -c1-200
timeout 60 ssh target 'export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus; gsettings set org.gnome.desktop.input-sources sources "[(\"xkb\", \"gb\"), (\"xkb\", \"us\")]"; gsettings set org.gnome.desktop.input-sources current 0; sleep 2; gsettings get org.gnome.desktop.input-sources sources; gsettings get org.gnome.desktop.input-sources xkb-options; gsettings get org.gnome.desktop.session idle-delay; cat /sys/class/tty/tty0/active; ps -eo user,args | grep -E "[g]reeter" | cut -c1-80; loginctl show-session $(loginctl list-sessions --no-legend | awk "\$3==\"mike\" && \$4==\"seat0\"{print \$1}") -p LockedHint -p Active'
mkdir -p pics; timeout 60 scp -q "target:p4/a2-greeter.*" pics/ 2>/dev/null; ls pics
(cd /home/claude/unity-distro && python3 /home/claude/coordinator/tools/stackcmp.py target | tail -2 | head -1)
echo "done $(date -u +%T)"
