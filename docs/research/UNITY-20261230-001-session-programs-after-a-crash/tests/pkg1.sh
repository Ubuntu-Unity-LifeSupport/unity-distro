#!/bin/bash
# pkg1.sh install|names|again|asked|update|off|logout|xend|published - target, as mike over ssh: rows of UNITY-20261230-001 on the built package
export LC_ALL=C XDG_RUNTIME_DIR=/run/user/1000 DEBIAN_FRONTEND=noninteractive
S() { echo 2020 | sudo -S -p "" "$@"; }
E="python3 $HOME/p4/end.py"
D=~/p4/unity-session_49.4+unity18_all.deb
ALL='nm-applet polkit-gnome-authentication-agent-1 indicator-application-service ayatana-indicator-messages-service unity-fallback-mount-helper evolution-alarm-notify'
six() { for p in $ALL; do printf '%s %s, ' "$p" "$(ps -u mike -o args= | grep -v "ld-linux\|grep\|bash" | grep -c "/$p")"; done; echo; }
look() { journalctl --user --since "$1" -o short-precise --no-pager | grep -E 'app-(nm|polkit|indicator|ayatana|unity.x2dfallback|org.gnome.Evolution)' | grep -E "Scheduled restart|Failed with|Main process exited|Start request" | cut -c8-190; six; }
case $1 in
install) sha256sum $D; S apt-get install -y --no-remove $D 2>&1 | grep "Setting up\|^E\|remove"; dpkg-query -W unity-session; dpkg --verify unity-session && echo "verify clean"; six ;;
names) for d in /usr/lib/systemd/user/app-*@autostart.service.d; do u=$(basename "$d" .d); printf '%s: drop-in %s, ' "$u" "$(ls "$d" | xargs)"; systemctl --user show "$u" -p LoadState -p Restart -p DropInPaths | sed 's|/usr/lib/systemd/user/.*/|.../|' | xargs -d '\n'; done ;;
again) $E nm-applet nm-applet; $E polkit-agent polkit-gnome-authentication-agent-1; $E indicator-application indicator-application-service; $E indicator-messages ayatana-indicator-messages-service
  $E mount-helper unity-fallback-mount-helper; $E alarm-notify evolution-alarm-notify ;;
question) rm -f /tmp/asked; echo "== asked at $(date +%T.%N | cut -c1-12)"
  systemd-run --user --collect --quiet bash -c 'pkexec /usr/bin/id -un > /tmp/asked 2>&1; echo "exit $? at $(date +%T.%N | cut -c1-12)" >> /tmp/asked'; sleep 3 ;;
answer) cat /tmp/asked; ps -C pkexec -o pid= | wc -l ;;
endagent) echo "agent ended at $(date +%T.%N | cut -c1-12)"; for q in $(ps -u mike -o pid=,args= | grep "[p]olkit-gnome-authentication-agent-1" | grep -v ld-linux | awk '{print $1}'); do kill -9 "$q"; done; sleep 3 ;;
limit) for n in 1 2 3 4 5 6 7; do echo "$n: $(six | grep -o 'indicator-application-service [01]')"; for q in $(ps -C indicator-applic -o pid=) $(ps -u mike -o pid=,args= | grep "[i]ndicator-application-service" | awk '{print $1}'); do kill -9 "$q" 2>/dev/null; done; sleep 1.4; done; sleep 3; six
  systemctl --user show 'app-indicator\x2dapplication@autostart.service' -p ActiveState -p Result -p NRestarts | xargs ;;
update) echo "== the package installed again in the running session"; before=$(ps -C nm-applet -o pid= | xargs); S apt-get install -y --reinstall $D 2>&1 | grep "Setting up\|^E"; sleep 3; echo "nm-applet before $before, after $(ps -C nm-applet -o pid= | xargs)"; six ;;
off) echo "== nm-applet switched off as the page Startup Applications does it"; mkdir -p ~/.config/autostart; printf '[Desktop Entry]\nType=Application\nName=NetworkManager Applet\nHidden=true\nX-Unity-Autostart-Off=true\n' > ~/.config/autostart/nm-applet.desktop
  S systemctl restart lightdm; sleep 70; six; systemctl --user show 'app-nm\x2dapplet@autostart.service' -p LoadState -p ActiveState | xargs; rm ~/.config/autostart/nm-applet.desktop ;;
login) S systemctl restart lightdm; sleep 75; six ;;
logout) t=$(date '+%F %T'); echo "== log out ($t)"; bash ~/p4/s.sh gdbus call --session --dest org.gnome.SessionManager --object-path /org/gnome/SessionManager --method org.gnome.SessionManager.Logout 1; sleep 12; look "$t" ;;
xend) t=$(date '+%F %T'); echo "== the X server ends ($t)"; for q in $(ps -C Xorg -o pid=); do S kill -9 "$q"; done; sleep 6; look "$t" ;;
published) S apt-get install -y --allow-downgrades --no-remove unity-session=49.4+unity17 2>&1 | grep "Setting up\|^E" ;;
esac
