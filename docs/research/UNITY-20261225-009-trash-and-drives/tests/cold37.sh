#!/bin/bash
# cold37.sh - target, right after a cold start: the first "Empty Trash" from the launcher's menu, as early as the launcher is there; the time until the request, on the bus
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1; export LC_ALL=C.UTF-8
until ps -C compiz -o pid= > /dev/null; do sleep .5; done; u=$(cut -d' ' -f1 /proc/uptime); until bash s.sh python3 kb.py wins 2>/dev/null | grep -q unity-launcher; do sleep .5; done; l=$(cut -d' ' -f1 /proc/uptime)
(bash s.sh dbus-monitor --session "type='method_call',interface='org.Nemo.FileOperations'" > /tmp/r37.bus 2>&1 &); sleep 1; echo "nemo running: $(ps -C nemo -o pid= | wc -l); io $(head -1 /proc/pressure/io | cut -d' ' -f2)"
S python3 rclick.py 32 768; sleep 1; S python3 mouse.py 165 767; t=$(cut -d' ' -f1 /proc/uptime)
for i in $(seq 1 90); do grep -q member=EmptyTrash /tmp/r37.bus && break; sleep .2; done; e=$(cut -d' ' -f1 /proc/uptime)
echo "$(dpkg-query -W unity | tr '\t' ' '): compiz at $u s, launcher at $l s, click ended at $t s, request by $e s ($(grep -c member=EmptyTrash /tmp/r37.bus)); files $(bash s.sh gio list trash: | wc -l)"; sleep 3; ps -C dbus-monitor -o pid= | xargs -r kill
