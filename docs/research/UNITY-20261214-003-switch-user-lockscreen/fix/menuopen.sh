#!/bin/bash
# menuopen.sh RUN - UNITY-20261214-003 on target2 (as mike over ssh): does the session menu of Unity's lock screen
# panel open? Locks mike's seat0 session (light-locker must be gone), waits WAIT s (default 7, as lockswitch.sh),
# clicks the session indicator and saves a screenshot of the root window through the session's own X client
# (import from imagemagick is not used; the caller takes the VM screenshot). Then presses Escape and prints the
# lockscreen panel service's start time and journal lines since the lock. The caller unlocks.
set -u
R=${1:?run}; WAIT=${2:-7}
export XDG_RUNTIME_DIR=/run/user/1000 LC_ALL=C
X() { DISPLAY=:0 XAUTHORITY=/home/mike/.Xauthority xdotool "$@"; }
S=$(loginctl list-sessions --no-legend | awk '$4=="seat0" && $3=="mike"{print $1}')
T0=$(date -u +%FT%TZ)
echo "== menuopen $R wait $WAIT $T0; session $S; light-locker $(pgrep -u mike -x light-locker || echo none)"
loginctl lock-session $S; sleep 1
echo "  lockscreen panel since $(systemctl --user show -p ActiveEnterTimestamp --value unity-panel-service-lockscreen.service)"
sleep $((WAIT - 1))
X mousemove 1252 14 click 1; sleep 2
echo "  clicked the session indicator at $(date -u +%T)Z; take the screenshot now"
