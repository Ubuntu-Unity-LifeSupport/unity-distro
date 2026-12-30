#!/bin/bash
# run2.sh gap|demand|window|window2|dropins|again|off - target: second part of the rows
export LC_ALL=C XDG_RUNTIME_DIR=/run/user/1000
S() { echo 2020 | sudo -S -p "" "$@"; }
E="python3 $HOME/p4/end.py"
U=~/.config/systemd/user
LIST='nm\x2dapplet polkit\x2dgnome\x2dauthentication\x2dagent\x2d1 indicator\x2dapplication ayatana\x2dindicator\x2dmessages unity\x2dfallback\x2dmount\x2dhelper org.gnome.Evolution\x2dalarm\x2dnotify'
case $1 in
login) S systemctl restart lightdm; sleep 80 ;;
gap) echo "== nemo-desktop, 70 s between the two"; $E nemo-desktop nemo-desktop 1; sleep 64; $E nemo-desktop nemo-desktop 1 ;;
demand) echo "== started by the next call?"
  for n in "com.canonical.hud /com/canonical/hud hud/hud-service" "org.gnome.zeitgeist.Engine /org/gnome/zeitgeist/log/activity /usr/bin/zeitgeist-daemon"; do set -- $n
    $E "$1" "$3" 1 | tail -1; bash ~/p4/s.sh gdbus introspect --session --dest "$1" --object-path "$2" --only-properties 2>&1 | head -1 | cut -c1-90; sleep 1
    ps -eo pid=,args= | grep -F "$3" | grep -v "grep\|bash" | cut -c1-90; done ;;
ask) (systemd-run --user --collect --quiet --unit="ask-$2" pkexec /usr/bin/true); sleep 3 ;;
asked) journalctl --user -u "ask-$2" -o cat --no-pager | tail -4 ;;
polkit) $E polkit-agent "polkit-gnome-authentication-agent-1" "$2" ;;
dropins) for a in $LIST; do d="$U/app-$a@autostart.service.d"; mkdir -p "$d"; printf '[Service]\nRestart=on-failure\nRestartSec=1s\nRestartPreventExitStatus=1\n' > "$d/50-test.conf"; done
  systemctl --user daemon-reload; S systemctl restart lightdm; sleep 80
  for a in $LIST; do systemctl --user show "app-$a@autostart.service" -p Id -p Restart | xargs; done ;;
again) $E nm-applet "nm-applet"; $E polkit-agent "polkit-gnome-authentication-agent-1"; $E indicator-application "indicator-application-service"
  $E indicator-messages "ayatana-indicator-messages-service"; $E mount-helper "unity-fallback-mount-helper"; $E alarm-notify "evolution-alarm-notify" ;;
off) for a in $LIST; do rm "$U/app-$a@autostart.service.d/50-test.conf"; rmdir "$U/app-$a@autostart.service.d"; done; systemctl --user daemon-reload; ls $U | head ;;
esac
