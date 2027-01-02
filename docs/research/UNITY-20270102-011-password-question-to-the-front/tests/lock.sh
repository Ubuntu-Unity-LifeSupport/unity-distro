#!/bin/bash
# lock.sh - target: the question covered, the session locked, Super+keys and clicks at the icon's place on the locked screen, unlocked: is the question still covered
S() { echo 2020 | sudo -S -p "" "$@"; }
sed -n '1,/^N() /p' ~/p4/ws.sh | sed '1,2d' > /tmp/p9fn.sh; . /tmp/p9fn.sh; cd ~/p4; export LC_ALL=C.UTF-8
st() { echo "   tty $(cat /sys/class/tty/tty0/active) LockedHint $(loginctl show-session "$(loginctl list-sessions --no-legend | awk '$3=="mike" && $4=="seat0"{print $1}')" -p LockedHint --value)"; }
T "before the lock"; st; S loginctl lock-sessions; sleep 6; st; T "locked"
S python3 mouse.py 32 ${1:-534}; sleep 2; K super+5 super+6 super+7 super+8; sleep 2; T "pressed while locked"; st
