#!/bin/bash
# owed12.sh STEP - target: rows of UNITY-20261223-012 that the Verifier missed, on the built package
export LC_ALL=C XDG_RUNTIME_DIR=/run/user/1000
S() { echo 2020 | sudo -S -p "" "$@"; }
A=~/.config/autostart
C="bash $HOME/p4/crit.sh click"
case $1 in
seed) mkdir -p $A ~/.local/bin; printf '#!/bin/sh\ntouch "/tmp/e-tool $1"\n' > ~/.local/bin/my-tool; chmod 755 ~/.local/bin/my-tool
  printf '[Desktop Entry]\nType=Application\nName=AA late\nExec=touch /tmp/e-late\nX-GNOME-Autostart-Delay=15\n' > $A/aa-late.desktop
  printf '[Desktop Entry]\nType=Application\nName=nm-applet\nHidden=true\nX-Unity-Autostart-Off=true\n' > $A/nm-applet.desktop
  bash ~/p4/page.sh 2>/dev/null ;;
state) for p in zeitgeist-datahub evolution-alarm-notify update-notifier uwidgets nm-applet light-locker; do printf '%s %s, ' "$p" "$(ps -eo args= | grep -v "grep\|bash" | grep -c "$p")"; done; echo
  ls -l --time-style=+%T /tmp/e-* 2>/dev/null | cut -d' ' -f6-; ls $A | xargs; echo "units of systemd now: $(systemctl --user list-unit-files 'app-*' --no-legend | wc -l)" ;;
reload) systemctl --user daemon-reload; sleep 1; for u in 'app-zeitgeist\x2ddatahub@autostart.service' 'app-nm\x2dapplet@autostart.service' 'app-aa\x2dlate@autostart.service'; do systemctl --user show "$u" -p Id -p LoadState -p ActiveState | xargs; done ;;
end) for q in $(ps -C unity-control-center -o pid=); do kill "$q"; done; rm -f $A/*.desktop /tmp/e-* ~/.local/bin/my-tool; ls -A $A | wc -l ;;
esac
