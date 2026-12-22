#!/bin/bash
# a3setup.sh setup|check|clean - UNITY-20261202-005/-004 on target as mike (sudo for the system fixtures).
# User copies in ~/.config/autostart, a test entry overridden in /etc/xdg/xdg-unity/autostart, a blacklisted test
# entry. All test files are listed here and removed by "clean".
set -u
cp=$(pgrep -u mike -x compiz | head -1)
[ -n "$cp" ] && export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=')
U=$HOME/.config/autostart
SUDO() { echo 2020 | sudo -S "$@" 2>/dev/null; }
case ${1:?} in
setup)
  mkdir -p $U
  sed 's/^X-GNOME-Autostart-Delay=.*/X-GNOME-Autostart-enabled=false/' /etc/xdg/autostart/update-notifier.desktop > $U/update-notifier.desktop
  sed 's/^X-GNOME-Autostart-Delay=.*/X-GNOME-Autostart-enabled=true/' /etc/xdg/autostart/ubuntu-advantage-notification.desktop > $U/ubuntu-advantage-notification.desktop
  { cat /etc/xdg/autostart/nemo-unity-autostart.desktop; echo "Hidden=true"; } > $U/nemo-unity-autostart.desktop
  grep -v '^X-GNOME-Autostart-Delay=' /etc/xdg/autostart/unity-indicator-appearance.desktop > $U/unity-indicator-appearance.desktop
  printf '#!/bin/sh\nexec sleep 86400\n' > /tmp/a5test-run && SUDO install -m 755 /tmp/a5test-run /usr/local/bin/a5test-run && rm -f /tmp/a5test-run
  printf '[Desktop Entry]\nType=Application\nName=a5test\nExec=/usr/local/bin/a5test-run xdgunity\n' > /tmp/a5.desktop
  SUDO install -D -m 644 /tmp/a5.desktop /etc/xdg/autostart/zz-a5test.desktop
  { cat /tmp/a5.desktop; echo "X-GNOME-Autostart-Delay=3"; } > /tmp/a5d.desktop
  SUDO install -D -m 644 /tmp/a5d.desktop /etc/xdg/xdg-unity/autostart/zz-a5test.desktop
  printf '[Desktop Entry]\nType=Application\nName=a5bl\nExec=/usr/local/bin/a5test-run blacklisted\nX-GNOME-Autostart-Delay=1\n' > /tmp/a5bl.desktop
  SUDO install -D -m 644 /tmp/a5bl.desktop /etc/xdg/autostart/zz-a5bl.desktop
  rm -f /tmp/a5.desktop /tmp/a5d.desktop /tmp/a5bl.desktop
  gsettings get org.cinnamon.SessionManager autostart-blacklist > $HOME/ascap/blacklist.orig
  python3 -c "import ast,sys; l=ast.literal_eval(open(sys.argv[1]).read().replace('@as ','')); l.append('zz-a5bl'); print(repr(l))" $HOME/ascap/blacklist.orig > /tmp/bl.new
  gsettings set org.cinnamon.SessionManager autostart-blacklist "$(cat /tmp/bl.new)"; rm -f /tmp/bl.new
  echo "setup done: $(ls $U | tr '\n' ' '); blacklist $(gsettings get org.cinnamon.SessionManager autostart-blacklist)" ;;
check)
  for a in xdgunity blacklisted; do
    for p in $(pgrep -u mike -f "[a]5test-run $a"); do echo "a5test $a: pid $p cg $(sed 's#.*/##' /proc/$p/cgroup)"; done
  done
  for u in "app-zz\\x2da5test@autostart.service" "app-zz\\x2da5bl@autostart.service" "app-unity\\x2dindicator\\x2dappearance@autostart.service"; do
    echo "$u $(systemctl --user show "$u" -p ActiveState -p ConditionResult -p NRestarts --value | tr '\n' ' ') drop-in: $(ls /run/user/$(id -u)/systemd/generator/"$u".d 2>/dev/null | tr '\n' ' ')"
  done ;;
clean)
  rm -f $U/update-notifier.desktop $U/ubuntu-advantage-notification.desktop $U/nemo-unity-autostart.desktop $U/unity-indicator-appearance.desktop
  rmdir $U 2>/dev/null
  SUDO rm -f /etc/xdg/autostart/zz-a5test.desktop /etc/xdg/xdg-unity/autostart/zz-a5test.desktop /etc/xdg/autostart/zz-a5bl.desktop /usr/local/bin/a5test-run
  SUDO rmdir /etc/xdg/xdg-unity/autostart /etc/xdg/xdg-unity 2>/dev/null
  [ -f $HOME/ascap/blacklist.orig ] && gsettings set org.cinnamon.SessionManager autostart-blacklist "$(cat $HOME/ascap/blacklist.orig)"
  echo "clean: ~/.config/autostart $(ls $U 2>&1 | head -1); xdg-unity $(ls /etc/xdg/xdg-unity 2>&1 | head -1); blacklist $(gsettings get org.cinnamon.SessionManager autostart-blacklist)" ;;
esac
