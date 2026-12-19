#!/bin/bash
# UNITY-20261215-006: signal dispositions of the running indicator-keyboard-service (read-only).
until p=$(pgrep -u mike -x compiz | head -1) && [ -n "$p" ] && [ "$(ps -o etimes= -p $p)" -ge 30 ]; do sleep 3; done
P=$(systemctl --user show -p MainPID --value indicator-keyboard.service)
echo "pid $P version $(dpkg-query -W -f '${Version}' indicator-keyboard)"
grep -E "SigCgt|SigBlk|SigIgn" /proc/$P/status
c=$(grep SigCgt /proc/$P/status | awk '{print $2}')
python3 -c "v=int('$c',16); print('SIGTERM caught:', bool(v>>14&1), ' SIGINT caught:', bool(v>>1&1))"
echo "signalfd descriptors: $(ls -l /proc/$P/fd | grep -c signalfd)"
echo "threads: $(ls /proc/$P/task | wc -l): $(cat /proc/$P/task/*/comm | tr '\n' ' ')"
