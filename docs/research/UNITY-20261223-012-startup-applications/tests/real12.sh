#!/bin/bash
# real12.sh install|seed|login|started|files|clean|published - target, as mike over ssh: the built package of UNITY-20261223-012
S() { echo 2020 | sudo -S -p "" "$@"; }
export LC_ALL=C XDG_RUNTIME_DIR=/run/user/1000 DEBIAN_FRONTEND=noninteractive
V=15.04.0+23.04.20230220-0ubuntu13+unity
A=~/.config/autostart
own() { printf '[Desktop Entry]\nType=Application\nName=%s\nExec=touch /tmp/e-%s\n%s# kept\n' "$1" "$1" "$2" > "$A/$1.desktop"; }
case $1 in
install)
  cd ~/p4 && sha256sum unity-control-center_${V}7_amd64.deb libunity-control-center1_${V}7_amd64.deb
  S apt-get install -y --no-remove ./unity-control-center_${V}7_amd64.deb ./libunity-control-center1_${V}7_amd64.deb 2>&1 | grep "Setting up\|^E\|remove"
  dpkg-query -W unity-control-center libunity-control-center1; dpkg --verify unity-control-center libunity-control-center1 && echo "verify clean" ;;
seed) mkdir -p $A; ls -A $A | wc -l; own a-off; own b-on; own c-late $'X-GNOME-Autostart-Delay=15\n'; own d-disabled $'X-GNOME-Autostart-enabled=false\n' ;;
login) rm -f /tmp/e-*; S systemctl restart lightdm; sleep "${2:-60}" ;;
started) date -u +%T; ls -l --time-style=+%T /tmp/e-* 2>/dev/null | awk '{print $6,$7}'; echo "session start $(ps -C cinnamon-session-binary,cinnamon-session-b -o lstart= | awk '{print $4}' | head -1)"
  for p in zeitgeist-datahub evolution-alarm-notify update-notifier firefox light-locker notify-osd nm-applet; do echo "$p: $(ps -eo comm=,args= | grep -v "grep\|bash" | grep -c "/[^ ]*$p\|^${p:0:15}")"; done ;;
files) cd $A && for f in *.desktop; do echo "-- $f"; grep -v "\]=" "$f"; done ;;
clean) for q in $(ps -C unity-control-center -o pid=); do kill "$q"; done; rm -f $A/*.desktop /tmp/e-*; ls -A $A | wc -l ;;
published) S apt-get install -y --allow-downgrades --no-remove unity-control-center=${V}6 libunity-control-center1=${V}6 2>&1 | grep "Setting up\|^E" ;;
esac
