#!/bin/bash
# twice.sh first|second|noexec-menu|noexec-choose|end - target: the question twice, with the place of its windows; "Empty Trash" while Nemo cannot be started. Pictures between the steps from the VirtualBox host
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1; export LC_ALL=C.UTF-8; n() { bash s.sh gio list trash: | wc -l; }
d() { for x in $(bash s.sh xprop -root _NET_CLIENT_LIST_STACKING | grep -o "0x[0-9a-f]*"); do bash s.sh xprop -id $x WM_CLASS | grep -q '"nemo", "Nemo"' && echo "  window of Nemo $x $(bash s.sh xwininfo -id $x | grep "Absolute\|Width\|Height" | tr -s ' ' | paste -sd' ')"; done; }
echo "== $1 $(date -u +%FT%TZ) $(dpkg-query -W unity | tr '\t' ' '); files $(n)"
case $1 in
first) ps -C nemo -o pid= | xargs -r kill; sleep 1; for i in 1 2 3; do echo t > ~/p9-w$i.txt; bash s.sh gio trash ~/p9-w$i.txt; done; S python3 rclick.py 32 768; sleep 1; S python3 mouse.py 165 767; sleep 4; d;;
second) S python3 rclick.py 32 768; sleep 1; S python3 mouse.py 165 767; sleep 4; d; S python3 mouse.py 695 465; sleep 2; echo "answered no, once; files $(n)"; d; S python3 mouse.py 695 465; sleep 2; echo "answered no, twice; files $(n)"; d;;
noexec-menu) ps -C nemo -o pid= | xargs -r kill; sleep 1; S chmod a-x /usr/bin/nemo; (bash s.sh dbus-monitor --session > /tmp/all.bus 2>&1 &); sleep 1; S python3 rclick.py 32 768; sleep 1;;
noexec-choose) S python3 mouse.py 165 767; sleep 18; S chmod a+x /usr/bin/nemo; echo "18 s after the choice: lines about Nemo or the trash on the whole session bus $(grep -ci "nemo\|trash" /tmp/all.bus) of $(wc -l < /tmp/all.bus); files $(n)"; d; ps -C dbus-monitor -o pid= | xargs -r kill;;
end) bash s.sh gio trash --empty; ls -l --time-style=+%F_%T /var/crash | awk '{print $6,$7}' | sort; ls -l /usr/bin/nemo | cut -c1-10;;
esac
