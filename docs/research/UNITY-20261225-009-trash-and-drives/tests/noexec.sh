#!/bin/bash
# noexec.sh - target: "Empty Trash" while Nemo cannot be started (the x bit taken away by the tester), then put back and chosen again; every call to org.Nemo and every start asked of the bus is listened to
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1; export LC_ALL=C.UTF-8; n() { bash s.sh gio list trash: | wc -l; }; echo "== noexec $(date -u +%FT%TZ) $(dpkg-query -W unity | tr '\t' ' ')"
bash s.sh gsettings set org.gnome.desktop.session idle-delay 0; ps -C nemo,update-notifier -o pid= | xargs -r kill; sleep 2; for i in 1 2; do echo t > ~/p9-x$i.txt; bash s.sh gio trash ~/p9-x$i.txt; done; b=$(n)
(bash s.sh dbus-monitor --session "destination='org.Nemo'" "type='method_call',member='StartServiceByName'" "type='error'" > /tmp/nx.bus 2>&1 &); sleep 2
S chmod a-x /usr/bin/nemo; t=$(date "+%F %T"); S python3 rclick.py 32 768; sleep 2; S python3 mouse.py 165 767; sleep 20
echo "files before $b, 20 s later $(n); nemo running $(ps -C nemo -o pid= | wc -l)"; grep -c "member=EmptyTrash" /tmp/nx.bus | sed 's/^/EmptyTrash calls: /'; grep "member=\|error\|string" /tmp/nx.bus | cut -c1-170 | sort | uniq -c | sort -rn | head -8
S journalctl -q --no-pager -o cat --since "$t" | grep -i "callwhen\|nemo" | sort | uniq -c | tail -5 | cut -c1-260
S chmod a+x /usr/bin/nemo; : > /tmp/nx.bus; S python3 rclick.py 32 768; sleep 2; S python3 mouse.py 165 767; sleep 6; echo "put back, chosen again: EmptyTrash calls $(grep -c "member=EmptyTrash" /tmp/nx.bus), nemo running $(ps -C nemo -o pid= | wc -l), files $(n)"
