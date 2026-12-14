#!/bin/bash
# gated-run.sh - UNITY-20261017-003 part 2: the target tests on the gated +unity12 build, in one boot, from builder.
# Each case is t12.sh or t12b.sh on target2; outputs go to logs/51-*..61-*. T2 (a real reboot) is run separately.
set -u
D=$(cd "$(dirname "$0")" && pwd)
L=$D/logs
bash /home/claude/work/b/unity-distro-1212-003/docs/research/UNITY-20261212-003-session-dialog-inactive-vt/boot-wait.sh 2>&1 | tail -1
ssh target2 'echo "== $(date -u +%FT%TZ) boot $(uptime -s); $(dpkg-query -W -f="cinnamon-session \${Version}" cinnamon-session); binary sha256 $(sha256sum < /usr/lib/x86_64-linux-gnu/cinnamon-session/cinnamon-session-binary | cut -c1-16); $(ps -o args= -C cinnamon-sessio | head -1)"; pgrep -x light-locker > /dev/null && echo "  light-locker running" || echo "  light-locker NOT running"' > $L/51-gated-boot.txt
run() { local f=$1; shift; ssh target2 "$*" > $L/$f 2>&1; echo "$f: $(grep -c -E 'WARNING: .*Cancelling the|WARNING: .*shell cancelled' $L/$f) cancel warnings"; }
run 52-g-t1b-unityshutdown-away.txt 'METHOD=UnityShutdown MODE=away WAIT=50 ~/p1/t12.sh run'
run 53-g-t1-requestreboot-away-gate.txt 'METHOD=RequestReboot MODE=away BLOCK=1 WAIT=50 ~/p1/t12.sh run'
run 54-g-t3-logout0-inhibitor-away.txt 'METHOD=Logout0 MODE=away INHIBIT=logout WAIT=50 ~/p1/t12.sh run'
run 55-g-t4-logout1-dbusrefuse-away.txt 'METHOD=Logout1 MODE=away REFUSE=dbus WAIT=50 ~/p1/t12.sh run'
run 56-g-t7a-dialog-open-then-away.txt '~/p1/t12b.sh t7a'
run 57-g-t6-logout0-unitylock.txt 'METHOD=Logout0 MODE=ulock INHIBIT=logout WAIT=20 ~/p1/t12.sh run'
run 58-g-t13-settle-1s.txt '~/p1/t12b.sh settle 1'
run 59-g-t16-xsmp-cancel-then-request.txt '~/p1/t12b.sh t16'
run 60-g-t5-unitylock-window.txt '~/p1/t12b.sh t5'
run 61-g-t6-back-during-grace.txt '~/p1/t12b.sh t6'
run 62-g-t7b-dialog-open-then-unitylock.txt '~/p1/t12b.sh t7b'
run 63-g-t12-power-key.txt '~/p1/t12b.sh t12'
