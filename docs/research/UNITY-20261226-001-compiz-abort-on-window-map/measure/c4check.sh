#!/bin/bash
# c4check.sh TAG - test machine, as mike, after a traced run (UNITY-20261226-001): is the desktop whole?
# The active window is a live one; a typed key reaches it; another client answers at once (no server grab left); no
# window of gnome-screenshot is left in the client list; a Super tap opens the Dash (picture); bamfdaemon's and the
# panel service's pids.
export DISPLAY=:0 LC_ALL=C; cd ~/p4; T=$1
t0=$(date +%s.%N); A=$(timeout 5 xprop -root _NET_ACTIVE_WINDOW | sed 's/.*# //'); t1=$(date +%s.%N)
echo "$T xprop -root answered in $(python3 -c "print(round($t1-$t0,2))") s; active window $A: $(timeout 5 xprop -id $A WM_CLASS 2>&1 | cut -c1-80)"
L=$(timeout 5 xprop -root _NET_CLIENT_LIST | sed 's/.*# //; s/,//g'); n=0; g=0; for w in $L; do n=$((n+1)); timeout 5 xprop -id $w WM_CLASS 2>/dev/null | grep -qi screenshot && g=$((g+1)); done
echo "$T client list: $n windows, of gnome-screenshot: $g; stacking list equal in size: $(timeout 5 xprop -root _NET_CLIENT_LIST_STACKING | sed 's/.*# //; s/,//g' | wc -w)"
echo "$T pids: compiz $(pidof compiz) bamfdaemon $(pidof bamfdaemon) unity-panel-service $(pidof unity-panel-service) unity-settings-daemon $(pidof unity-settings-daemon)"
timeout 10 python3 kb.py key esc; sleep 0.5; timeout 10 python3 kb.py key down:super sleep:0.08 up:super; sleep 1.5; timeout 10 python3 kb.py key c 4 c h k; sleep 1; timeout 20 python3 kb.py shot $T-c4-dash; timeout 10 python3 kb.py key esc; sleep 0.5; timeout 10 python3 kb.py key esc; sleep 0.5; timeout 20 python3 kb.py shot $T-c4-after
echo "$T Super tap, typed 'c4chk' into the Dash, picture $T-c4-dash.png; closed, picture $T-c4-after.png"
