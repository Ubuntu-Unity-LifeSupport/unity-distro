#!/bin/bash
# rows.sh 6b|7|8 - target, as mike: rows 6 to 8 of UNITY-20261223-008. "During
# the wait": the login's compiz starts 24 s late by a start delay (drop-in).
# Processes are only looked at, by exact command name; none is ended here.
S() { echo 2020 | sudo -S -p "" "$@"; }
export LC_ALL=C DISPLAY=:0 XAUTHORITY=/home/mike/.Xauthority XDG_RUNTIME_DIR=/run/user/1000
export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus
d=~/.config/systemd/user/unity7.service.d
t0=$(gnudate +%s)
pids() { ps -C "$1" -o pid= | tr -d '\n '; }
st() {
  echo "  +$(( $(gnudate +%s) - t0 )) s $1: script [$(pids unity-session-n)] nemo-desktop [$(pids nemo-desktop)] compiz [$(pids compiz)]" \
    "area$(xprop -root _GTK_WORKAREAS_D0 2>&1 | sed 's/.*=//;s/.*not found.*/ none/')"
}
login() {
  S systemctl stop lightdm; sleep 3
  mkdir -p "$d"; printf '[Service]\nExecStartPre=/bin/sleep 24\nTimeoutStartSec=300\n' > "$d/99-test-late.conf"
  systemctl --user daemon-reload; S systemctl start lightdm; t0=$(gnudate +%s)
  for i in $(seq 1 300); do [ -n "$(pids unity-session-n)$(pids nemo-desktop)" ] && break; sleep 0.1; done
  rm -f "$d/99-test-late.conf"; rmdir "$d"; sleep 3; st "waiting"
}
show() {
  timeout 20 gdbus call --session --dest org.freedesktop.FileManager1 --object-path /org/freedesktop/FileManager1 \
    --method org.freedesktop.FileManager1.ShowItems "['file:///home/mike/p4/warm.sh']" "" 2>&1 | head -2
  sleep 4
  p=$(gdbus call --session --dest org.freedesktop.DBus --object-path / --method org.freedesktop.DBus.GetConnectionUnixProcessID \
    org.freedesktop.FileManager1 2>&1 | grep -o ' [0-9]*' | tr -d ' ')
  echo "  owner: $(ps -o pid=,args= -p "$p")"
  for w in $(xprop -root _NET_CLIENT_LIST 2>/dev/null | sed 's/.*# //;s/,//g'); do
    xprop -id "$w" WM_CLASS _NET_WM_NAME 2>/dev/null | tr '\n' ' '; echo
  done | grep -i nemo | sed 's/^/  window /'
}
echo "== $1"
case $1 in
6b)
  login
  gdbus call --session --dest org.gnome.SessionManager --object-path /org/gnome/SessionManager --method org.gnome.SessionManager.Logout 1
  sleep 12; st "12 s after logout"; sleep 20; st "32 s after logout"
  loginctl list-sessions --no-legend | awk '{print "  session", $1, $3, $4, $6}' ;;
7)
  login
  gsettings set org.nemo.desktop show-desktop-icons false; sleep 3; st "icons off, 3 s later"
  gsettings set org.nemo.desktop show-desktop-icons true; sleep 3; st "icons on again, 3 s later"
  sleep 28; st "later"
  gsettings set org.nemo.desktop show-desktop-icons false; sleep 5; st "off when all runs"
  gsettings set org.nemo.desktop show-desktop-icons true; sleep 6; st "on again"
  gsettings reset org.nemo.desktop show-desktop-icons ;;
8)
  login; echo " during the wait"; show; st "after the call"
  sleep 28; st "later"; echo " after the wait"; show ;;
esac
