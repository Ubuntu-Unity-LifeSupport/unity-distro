#!/bin/bash
# envset.sh on|off - UNITY-20261214-003 on target2 (as mike over ssh): DESIGN test 9. "on" gives
# indicator-session.service the session's XDG_SEAT, XDG_SEAT_PATH and XDG_SESSION_ID (read from the unity-session
# process) with a temporary runtime drop-in and restarts it; "off" removes the drop-in and restarts it. Run state.sh
# afterwards for the result.
set -u
export XDG_RUNTIME_DIR=/run/user/1000
D=$XDG_RUNTIME_DIR/systemd/user/indicator-session.service.d
case ${1:?on|off} in
  on)
    p=$(pgrep -u mike -x unity-session | head -1)
    v=$(sudo cat /proc/$p/environ | tr '\0' '\n' | grep -E '^XDG_(SEAT|SEAT_PATH|SESSION_ID)=' | tr '\n' ' ')
    echo "== envset on $(date -u +%FT%TZ): $v"
    printf '%s\n' '[Service]' "Environment=$v" > "$D/90-t003-seat-env.conf" ;;
  off)
    echo "== envset off $(date -u +%FT%TZ)"
    rm -f "$D/90-t003-seat-env.conf" ;;
esac
systemctl --user daemon-reload; systemctl --user restart indicator-session.service; sleep 3
ls "$D" | sed 's/^/  drop-in: /'
