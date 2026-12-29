#!/bin/bash
# look13.sh scale|light|rtl|back - target, as mike over ssh: the package under scale 2, a light theme, right to left; back puts all of it back
S() { echo 2020 | sudo -S -p "" "$@"; }
export XDG_RUNTIME_DIR=/run/user/1000
fresh() { systemctl --user restart 'app-notify\x2dosd\x2dunity@autostart.service'; sleep 2; }
g() { bash ~/p4/s.sh gsettings "$@"; }
L=/usr/share/locale-langpack/he
case $1 in
scale) g set com.ubuntu.user-interface scale-factor "{'Virtual-1': 16}"; sleep 5; fresh; bash ~/p4/r13.sh longdef 20; sleep 3 ;;
light) g set com.ubuntu.user-interface scale-factor "{'Virtual-1': 8}"; g set org.gnome.desktop.interface gtk-theme Yaru; sleep 4; fresh; bash ~/p4/r13.sh title 30; bash ~/p4/r13.sh longdef 30; sleep 3 ;;
rtl)
  g reset org.gnome.desktop.interface gtk-theme
  [ -e $L ] && { echo "$L is there"; exit 1; }
  mkdir -p ~/p4/he && cd ~/p4/he && apt-get download language-pack-gnome-he-base > /dev/null 2>&1; dpkg -x language-pack-gnome-he-base_*.deb x
  S mkdir -p $L/LC_MESSAGES; S cp x$L/LC_MESSAGES/gtk30.mo $L/LC_MESSAGES/
  systemctl --user set-environment LANGUAGE=he; fresh; systemctl --user unset-environment LANGUAGE
  bash ~/p4/r13.sh title 30; bash ~/p4/r13.sh longdef 30; sleep 3; S python3 ~/p4/ptr.py move 124 460 wait 1 ;;
back) S rm $L/LC_MESSAGES/gtk30.mo; S rmdir $L/LC_MESSAGES $L; rm -r ~/p4/he; fresh; g get org.gnome.desktop.interface gtk-theme; g get com.ubuntu.user-interface scale-factor; ls -d $L 2>&1 | tail -1 ;;
esac
