#!/bin/bash
# prtloop.sh TAG N - test machine, as mike, session unlocked (UNITY-20261226-001): the PrintScreen key N
# times as a user presses it (uinput keyboard), 1.5 s apart; the session's own handler runs gnome-screenshot, which
# saves a file into the pictures folder. No tracer. compiz's pid and the journal's abort lines before and after; the
# number of new picture files.
export DISPLAY=:0 LC_ALL=C; cd ~/p4; T=$1; N=$2; S=$(date +"%Y-%m-%d %H:%M:%S"); P="$(xdg-user-dir PICTURES)"; n0=$(ls "$P" | wc -l)
echo "$T unity $(dpkg-query -W -f '${Version}' unity) compiz $(dpkg-query -W -f '${Version}' compiz-core); start $(date -u +%T); compiz pid $(pidof compiz); tracer $(pidof bpftrace || echo no); load $(cut -d' ' -f1 /proc/loadavg); VT $(cat /sys/class/tty/tty0/active)"
for i in $(seq $N); do timeout 10 python3 kb.py key print; sleep 1.5; done; sleep 2
echo "$T end $(date -u +%T): presses $N, new picture files $(( $(ls "$P" | wc -l) - n0 )); compiz pid $(pidof compiz); abort lines in the journal since the start: $(journalctl -b --since "$S" --no-pager | grep -c 'invalid pointer'); dumps: $(journalctl -b --since "$S" --no-pager | grep -c 'unity7.service: Main process exited, code=dumped'); load $(cut -d' ' -f1 /proc/loadavg); VT $(cat /sys/class/tty/tty0/active)"
