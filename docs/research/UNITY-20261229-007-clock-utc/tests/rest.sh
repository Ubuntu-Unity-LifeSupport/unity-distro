#!/bin/bash
# rest.sh - target, as mike: zone changed while the clock runs; no timedated at all; an ordinary login
S() { echo 2020 | sudo -S -p "" "$@"; }
export LC_ALL=C XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus
label() { gdbus call --session --dest com.canonical.indicator.datetime --object-path /com/canonical/indicator/datetime --method org.gtk.Actions.Describe desktop-header 2>&1 | grep -o "'label': <'[^']*'>" | sed "s/.*<'//;s/'>//"; }
z=$(timedatectl show -p Timezone --value)
for n in Asia/Tokyo America/New_York $z; do S timedatectl set-timezone $n; sleep 2; echo "zone $n: label $(label), date says $(TZ=$n date +%H:%M)"; done
sleep 35; echo "timedated now: $(systemctl is-active systemd-timedated)"
S timedatectl set-timezone Asia/Tokyo; sleep 2; echo "changed after the service had ended itself: label $(label), date says $(TZ=Asia/Tokyo date +%H:%M)"; S timedatectl set-timezone $z; sleep 2; echo "back: $(label) $(date +%H:%M)"
S systemctl mask --runtime --now systemd-timedated.service dbus-org.freedesktop.timedate1.service 2>&1 | tail -1
bash ~/p4/first-label.sh; sleep 3; echo "masked: label $(label), date says $(date +%H:%M)"
S systemctl unmask --runtime systemd-timedated.service dbus-org.freedesktop.timedate1.service; S systemctl daemon-reload
timedatectl show -p Timezone; ls -l /etc/localtime
S systemctl restart lightdm; sleep 25; echo "ordinary login: label $(label), date says $(date +%H:%M)"
journalctl --user -b --since "-5min" --no-pager -o cat -u indicator-datetime | grep -v "Calendar.desktop\|Unrecognized\|ed indicator\|ing indicator" | sort | uniq -c | head
journalctl -b --no-pager -o short | grep -i "segfault\|dumped core\|code=dumped" | tail -5
stat -c '%n %s %y' /var/crash/* 2>/dev/null
