#!/bin/bash
# look12.sh all|scale|light|rtl|back - target: the page under scale 2, a light theme, right to left; "all": the overview of System Settings
S() { echo 2020 | sudo -S -p "" "$@"; }
export XDG_RUNTIME_DIR=/run/user/1000
g() { bash ~/p4/s.sh gsettings "$@"; }
L=/usr/share/locale-langpack/he
stop() { for q in $(ps -C unity-control-center -o pid=); do kill "$q"; done; sleep 1; }
page() { stop; systemd-run --user --collect --quiet "$@" unity-control-center $P; sleep 4; }
P=startup
case $1 in
all) g set org.gnome.desktop.input-sources current 0; g reset org.gnome.desktop.input-sources sources; g set org.gnome.desktop.input-sources sources "[('xkb', 'gb'), ('xkb', 'us')]"; g get org.gnome.desktop.input-sources sources
  P=; page ;;
scale) stop; g set com.ubuntu.user-interface scale-factor "{'Virtual-1': 16}"; sleep 5; page ;;
light) stop; g set com.ubuntu.user-interface scale-factor "{'Virtual-1': 8}"; g set org.gnome.desktop.interface gtk-theme Yaru; sleep 4; page; bash ~/p4/crit.sh click 600 349 ;;
rtl) stop; g reset org.gnome.desktop.interface gtk-theme
  [ -e $L ] && { echo "$L is there"; exit 1; }
  mkdir -p ~/p4/he && cd ~/p4/he && apt-get download language-pack-gnome-he-base > /dev/null 2>&1; dpkg -x language-pack-gnome-he-base_*.deb x
  S mkdir -p $L/LC_MESSAGES; S cp x$L/LC_MESSAGES/gtk30.mo $L/LC_MESSAGES/; sleep 2; page --setenv=LANGUAGE=he ;;
back) stop; S rm $L/LC_MESSAGES/gtk30.mo; S rmdir $L/LC_MESSAGES $L; rm -r ~/p4/he; g get org.gnome.desktop.interface gtk-theme; g get com.ubuntu.user-interface scale-factor; ls -d $L 2>&1 | tail -1 ;;
esac
