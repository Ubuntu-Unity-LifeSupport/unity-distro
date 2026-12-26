#!/bin/bash
# shotloop.sh TAG N GAP - test machine, as mike, session unlocked (UNITY-20261226-001): N pictures with
# gnome-screenshot -f, GAP seconds apart, no tracer; compiz's pid and the journal's abort lines before and after.
export DISPLAY=:0 LC_ALL=C; T=$1; N=$2; G=$3; S=$(date +"%Y-%m-%d %H:%M:%S")
echo "$T unity $(dpkg-query -W -f '${Version}' unity) compiz $(dpkg-query -W -f '${Version}' compiz-core); start $(date -u +%T); compiz pid $(pidof compiz); tracer $(pidof bpftrace || echo no); load $(cut -d' ' -f1 /proc/loadavg); VT $(cat /sys/class/tty/tty0/active)"
ok=0; for i in $(seq $N); do gnome-screenshot -f /tmp/shotloop.png >/dev/null 2>&1 && ok=$((ok+1)); sleep $G; done
echo "$T end $(date -u +%T): pictures taken $ok of $N; compiz pid $(pidof compiz); abort lines in the journal since the start: $(journalctl -b --since "$S" --no-pager | grep -c 'invalid pointer'); dumps: $(journalctl -b --since "$S" --no-pager | grep -c 'unity7.service: Main process exited, code=dumped'); load $(cut -d' ' -f1 /proc/loadavg); VT $(cat /sys/class/tty/tty0/active)"
