#!/bin/bash
# pin.sh files|state TAG|clean - target, as mike over ssh (UNITY-20270101-005): three ordinary desktop files of one's own, outside and inside the usual directories; what the launcher has stored
S() { echo 2020 | sudo -S -p "" "$@"; }
export LC_ALL=C; cd ~/p4 || exit 1
DESK=$(bash s.sh xdg-user-dir DESKTOP)
F=("$DESK/p5-desk.desktop" /opt/p5/p5-opt.desktop "$HOME/.local/share/applications/p5-own.desktop")
case $1 in
files)
  bash s.sh gsettings get com.canonical.Unity.Launcher favorites > pin-before.txt; S mkdir -p /opt/p5
  for f in "${F[@]}"; do n=$(basename "$f" .desktop)
    printf '[Desktop Entry]\nType=Application\nName=%s\nExec=xterm -class %s -T %s\nIcon=utilities-terminal\nStartupWMClass=%s\nTerminal=false\n' "$n" "$n" "$n" "$n" > /tmp/$n.desktop
    case $f in /opt/*) S install -m 755 /tmp/$n.desktop "$f" ;; *) mkdir -p "$(dirname "$f")"; install -m 755 /tmp/$n.desktop "$f" ;; esac; ls -la "$f"; done ;;
state) echo "$(date -u +%T) $2: unity $(dpkg-query -W -f '${Version}' unity), session $(loginctl list-sessions --no-legend | awk '$4=="seat0"{print $1,$3}')"; bash s.sh gsettings get com.canonical.Unity.Launcher favorites | tr ',' '\n' | grep -n "firefox_\|p5-\|firefox_\|unity://" ;;
clean) bash s.sh gsettings set com.canonical.Unity.Launcher favorites "$(cat pin-before.txt)"; rm -f "${F[0]}" "${F[2]}"; S rm -f /opt/p5/p5-opt.desktop; S rmdir /opt/p5; bash s.sh gsettings get com.canonical.Unity.Launcher favorites | cmp - pin-before.txt && echo "favourites as before" ;;
esac
