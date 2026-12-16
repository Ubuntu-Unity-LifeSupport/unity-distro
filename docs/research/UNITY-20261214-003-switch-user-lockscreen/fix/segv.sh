#!/bin/bash
# segv.sh - UNITY-20261214-003 on target2 (as mike over ssh): DESIGN test 11, crash part. kill -SEGV of
# indicator-session-service's main process; 8 s later prints NRestarts, the new pid and its switch-to-user state.
# Run state.sh afterwards for its seat subscriptions.
set -u
export XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus LC_ALL=C
u=indicator-session.service
n0=$(systemctl --user show -p NRestarts --value $u); p0=$(systemctl --user show -p MainPID --value $u)
echo "== segv $(date -u +%FT%TZ): pid $p0, NRestarts $n0"
kill -SEGV $p0; sleep 8
echo "  NRestarts $(systemctl --user show -p NRestarts --value $u), pid $(systemctl --user show -p MainPID --value $u), $(systemctl --user is-active $u)"
gdbus call --session -d com.canonical.indicator.session -o /com/canonical/indicator/session -m org.gtk.Actions.DescribeAll \
  | grep -oE "'switch-to-user': \([^)]*\)" | sed 's/^/  /'
