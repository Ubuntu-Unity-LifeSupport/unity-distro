#!/bin/bash
# c4key.sh TAG - test machine, as mike, after a traced run (UNITY-20261226-001): a terminal is started, the command
# "touch /tmp/c4key<TAG>" is typed into it with the uinput keyboard, and the file is looked for: did the keys reach
# the active window.
export DISPLAY=:0 LC_ALL=C; cd ~/p4; T=$(echo "$1" | tr -cd 'a-z0-9'); F=/tmp/c4key$T; rm -f -- "$F"
setsid xterm -T c4key >/dev/null 2>&1 & sleep 3
A=$(xprop -root _NET_ACTIVE_WINDOW | sed 's/.*# //'); echo "$1 active window $A: $(xprop -id $A WM_CLASS 2>&1 | cut -c1-60)"
timeout 20 python3 kb.py key type:touch space slash type:tmp slash type:c4key$T enter; sleep 1
echo "$1 command typed into the active window ran: $(test -e "$F" && echo yes || echo NO)"
timeout 10 python3 kb.py key type:exit enter; sleep 1; echo "$1 xterm left: $(pidof xterm | wc -w)"
