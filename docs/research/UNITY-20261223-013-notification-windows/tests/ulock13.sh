#!/bin/bash
# ulock13.sh prepare|during|back - target: the built package under Unity's own lock. light-locker is ended by its PID for the row (test machine), so that Unity's own lock answers Ctrl+Alt+L; back: a new login
S() { echo 2020 | sudo -S -p "" "$@"; }
export XDG_RUNTIME_DIR=/run/user/1000
case $1 in
prepare)
  S env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-remove ~/p4/notify-osd_0.9.35+20.04.20191129-3+unity5_amd64.deb 2>&1 | grep "Setting up\|^E"
  S systemctl restart lightdm; sleep 60
  for q in $(ps -C light-locker -o pid=); do kill "$q"; done; sleep 2; echo "light-locker running: $(ps -C light-locker -o pid= | wc -l)"
  bash ~/p4/r13.sh resident 300; sleep 2 ;;
during) echo "login screens: $(ps -C lightdm-gtk-greeter,unity-greeter -o pid= | wc -l), VT $(cat /sys/class/tty/tty0/active), GetActive $(bash ~/p4/s.sh gdbus call --session --dest com.canonical.Unity --object-path /org/gnome/ScreenSaver --method org.gnome.ScreenSaver.GetActive 2>&1 | cut -c1-80)"
  bash ~/p4/r13.sh longdef 300; sleep 2; cat ~/p4/r13-longdef.txt ;;
after) echo "GetActive $(bash ~/p4/s.sh gdbus call --session --dest com.canonical.Unity --object-path /org/gnome/ScreenSaver --method org.gnome.ScreenSaver.GetActive 2>&1 | cut -c1-80)"; cat ~/p4/r13-resident.txt ~/p4/r13-longdef.txt ;;
icon)
  systemctl --user restart 'app-notify\x2dosd\x2dunity@autostart.service'; sleep 2; bash ~/p4/r13.sh icondata 20; sleep 3 ;;
esac
