#!/bin/bash
# logout-b.sh N [PREFIX] - UNITY-20261212-020 arm B, the logout half of one cycle, on builder: wait until the seat0 session is
# at least 60 s old, Logout(1) through logout.sh, then result.sh. No lightdm restart: the greeter appears and the
# next login is typed into it from the session (vbox type_text), the ordinary user path.
set -u
N=$1; X=${2:-B}
until a=$(timeout 15 ssh -o ConnectTimeout=5 -o BatchMode=yes target2 'c=$(pgrep -u mike -x compiz | head -1); [ -n "$c" ] && ps -o etimes= -p $c | tr -d " "' 2>/dev/null) && [ -n "$a" ] && [ "$a" -ge 60 ]; do sleep 5; done
timeout 30 ssh target2 "sudo bash ~/p1/logout.sh $X$N" | head -1
timeout 150 ssh target2 "sudo bash ~/p1/result.sh $X$N" | head -1
timeout 15 ssh target2 'loginctl list-sessions --no-legend | grep -c -E "lightdm .*greeter"' | sed 's/^/   greeter sessions: /'
