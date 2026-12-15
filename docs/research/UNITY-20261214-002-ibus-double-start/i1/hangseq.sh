#!/bin/bash
# hangseq.sh TAG - UNITY-20261214-002, on target2 (as mike over ssh, sudo): repeats the sequence before the one
# indicator-keyboard stop timeout seen in logs/16: func.sh restart (kill ibus-daemon, start `ibus-daemon -drx` from
# ssh), kill that daemon, `systemctl restart lightdm`, then func.sh replace and logout; reports how
# indicator-keyboard.service stopped.
set -u
until p=$(pgrep -u mike -x compiz | head -1) && [ -n "$p" ] && [ "$(ps -o etimes= -p $p)" -ge 60 ]; do sleep 5; done
echo "== hangseq $1 $(date -u +%FT%TZ); u-s-d $(dpkg-query -W -f='${Version}' unity-settings-daemon)"
bash /home/mike/p1/func.sh restart | grep -E 'engine|CRITICAL'
for p in $(pgrep -u mike -x ibus-daemon); do kill "$p"; done
sudo systemctl restart lightdm; sleep 10
until p=$(pgrep -u mike -x compiz | head -1) && [ -n "$p" ] && [ "$(ps -o etimes= -p $p)" -ge 60 ]; do sleep 5; done
t0=$(date '+%F %T')
bash /home/mike/p1/func.sh replace | grep -E 'running|old session'
sleep 110
J=$(sudo journalctl _UID=1000 -b --since "$t0" --no-pager -o short-monotonic | grep 'indicator-keyboard.service')
a=$(echo "$J" | grep -m1 'Stopping indicator-keyboard' | sed 's/^\[ *\([0-9.]*\)\].*/\1/')
b=$(echo "$J" | grep -m1 'Stopped indicator-keyboard' | sed 's/^\[ *\([0-9.]*\)\].*/\1/')
echo "RESULT $1: indicator-keyboard stop $(awk -v a="${a:-0}" -v b="${b:-0}" 'BEGIN{printf "%.2f", b-a}') s, timed out: $(echo "$J" | grep -c 'timed out')"
sudo systemctl restart lightdm
