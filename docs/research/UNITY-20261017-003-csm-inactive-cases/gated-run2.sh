#!/bin/bash
# gated-run2.sh - UNITY-20261017-003 part 2: the target tests on the rebuilt gated +unity12 (4cf58c2), first boot:
# every case that leaves the session running. Outputs logs/71-*..86-*. The cases that end the session or the machine
# (T10 logouts and SIGTERM, T2, T8) follow in later boots, run one by one.
set -u
D=$(cd "$(dirname "$0")" && pwd)
L=$D/logs
bash /home/claude/work/b/unity-distro-1212-003/docs/research/UNITY-20261212-003-session-dialog-inactive-vt/boot-wait.sh 2>&1 | tail -1
ssh target2 'echo "== $(date -u +%FT%TZ) boot $(uptime -s); $(timedatectl show -p NTPSynchronized); $(dpkg-query -W -f="cinnamon-session \${Version}" cinnamon-session); binary sha256 $(sha256sum < /usr/lib/x86_64-linux-gnu/cinnamon-session/cinnamon-session-binary | cut -c1-16); $(ps -o args= -C cinnamon-sessio | head -1)"; pgrep -x light-locker > /dev/null && echo "  light-locker running" || echo "  light-locker NOT running"' > $L/71-r2-boot.txt
run() { local f=$1; shift; ssh target2 "$*" > $L/$f 2>&1; echo "$f done"; }
run 72-r2-t1b-unityshutdown-away.txt 'METHOD=UnityShutdown MODE=away WAIT=50 ~/p1/t12.sh run'
run 73-r2-t1-requestreboot-away-gate.txt 'METHOD=RequestReboot MODE=away BLOCK=1 WAIT=50 ~/p1/t12.sh run'
run 74-r2-t3-logout0-inhibitor-away.txt 'METHOD=Logout0 MODE=away INHIBIT=logout WAIT=50 ~/p1/t12.sh run'
run 75-r2-t4-logout1-dbusrefuse-away.txt 'METHOD=Logout1 MODE=away REFUSE=dbus WAIT=50 ~/p1/t12.sh run'
run 76-r2-t7a-dialog-open-then-away.txt '~/p1/t12b.sh t7a'
run 77-r2-unitylock-logout0.txt 'METHOD=Logout0 MODE=ulock INHIBIT=logout WAIT=20 ~/p1/t12.sh run'
run 78-r2-t13-settle-1s.txt '~/p1/t12b.sh settle 1'
run 79-r2-t13-settle-2.7s.txt '~/p1/t12b.sh settle 2.7'
run 80-r2-t16-xsmp-cancel-then-request.txt '~/p1/t12b.sh t16'
run 81-r2-t5-unitylock-window.txt '~/p1/t12b.sh t5'
run 82-r2-t6-back-during-grace.txt '~/p1/t12b.sh t6'
run 83-r2-t7b-dialog-open-then-unitylock.txt '~/p1/t12b.sh t7b'
run 84-r2-t12-power-key.txt '~/p1/t12b.sh t12'
run 85-r2-t15-unity-replace.txt '~/p1/t12b.sh t15'
ssh target2 'echo "== T11 $(date -u +%FT%TZ): XSMP SaveYourself traffic in this boot, per minute"; journalctl --user -b --no-pager -q -o short-monotonic -t cinnamon-session | grep -E "xsmp_query_end_session|xsmp_save|SaveYourself|save_yourself" | awk "{t=int(substr(\$2,1,length(\$2)-1)/60); c[t]++} END {for (k in c) print \"  minute \" k \": \" c[k]}" | sort -k2 -n; echo "-- cancels (s since boot)"; journalctl --user -b --no-pager -q -o short-monotonic -t cinnamon-session | grep -E "Cancelling the end of session" | awk "{print \$2}" | tr -d "]" | xargs echo' > $L/86-r2-t11-saveyourself-traffic.txt 2>&1
echo "boot-1 batch done"
